// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721Receiver.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/introspection/IERC165.sol";
import "@openzeppelin/contracts/utils/Address.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";




contract NFTMarketplace is ReentrancyGuard, IERC721Receiver {
    struct Listing {
        address seller;
        address nftContract;
        uint    tokenId;
        uint    price;
        string currency;
        bool    active;
    }

    struct Auction {
        address seller;
        address nftContract;
        uint tokenId;  
        uint startPrice;
        uint highestBid;
        address highestBidder;
        uint endTime;
        bool active;
        string currency;
    }

    // 挂单映射
    mapping(uint => Listing) public listings;
    uint public listingCounter;


    // 拍卖映射
    mapping(uint => Auction) public auctions;
    uint public auctionCounter;

    mapping(string => address) public currencyContractMappings;
    mapping(string => bool) public allowedCurrency;

    // 平台手续费（基点，10000 = 100%）
    uint public platformFee = 250; //2.5%

    // 手续费接收地址
    address public feeRecipient;


     /**
     * @dev NFT上架事件
     */
    event NFTListed(
        uint256 indexed listingId,
        address indexed seller,
        address indexed nftContract,
        uint256 tokenId,
        uint256 price,
        string currency
    );
    
    /**
     * @dev NFT下架事件
     */
    event NFTDelisted(
        uint256 indexed listingId
    );
    
    /**
     * @dev 价格更新事件
     */
    event PriceUpdated(
        uint256 indexed listingId,
        uint256 newPrice
    );
    
    /**
     * @dev NFT售出事件
     */
    event NFTSold(
        uint256 indexed listingId,
        address indexed buyer,
        address indexed seller,
        uint256 price,
        string currency
    );
    
    /**
     * @dev 拍卖创建事件
     */
    event AuctionCreated(
        uint256 indexed auctionId,
        address indexed seller,
        address indexed nftContract,
        uint256 tokenId,
        uint256 startPrice,
        string currency,
        uint256 endTime
    );
    
    /**
     * @dev 出价事件
     */
    event BidPlaced(
        uint256 indexed auctionId,
        address indexed bidder,
        uint256 amount,
        string currency
    );
    
    /**
     * @dev 拍卖结束事件
     */
    event WithdrawCompleted(
        uint256 indexed auctionId,
        address indexed competitor,
        uint256 amount,
        string currency
    );

    /**
     * @dev 拍卖结束事件
     */
    event AuctionEnded(
        uint256 indexed auctionId,
        address indexed winner,
        uint256 finalPrice,
        string currency
    );

    address owner;


    /**
     * @dev 构造器
     * @param _feeRecipient 手续费接收地址
     */
    constructor(address _feeRecipient) {
        require(_feeRecipient != address(0), "Invalid fee recipient");
        feeRecipient = _feeRecipient;
        allowedCurrency["ETH"] = true;
        currencyContractMappings["ETH"] = address(0);
        owner = msg.sender;
    }

    // 待退款映射（用于拍卖）
    mapping(uint256 => mapping(address => uint256)) public pendingReturns;

    function onERC721Received(
        address operator,
        address from,
        uint256 tokenId,
        bytes calldata data
    ) external pure override returns (bytes4) {
        return IERC721Receiver.onERC721Received.selector;
    }

    /**
     * 上架nft (nft所有者操作)
     */
    function listNFT (address nftContract, uint tokenId, uint price, string calldata currency) 
        external
        returns (uint)
    {
        require(allowedCurrency[currency], "invalid currency");
        require(price > 0, "Price must be greater than 0");
        require(nftContract != address(0), "Invalid NFT contract");
        

        IERC721 nft = IERC721(nftContract);

        // 验证所有权
        require(nft.ownerOf(tokenId) == msg.sender, "not owner");
        // 验证授权
        require(nft.getApproved(tokenId) == address(this) || nft.isApprovedForAll(msg.sender, address(this)) , "market unauthorized");

        // 创建挂单
        listingCounter++;

        listings[listingCounter] = Listing(
            {
                seller: msg.sender,
                nftContract: nftContract,
                tokenId: tokenId,
                price: price,
                currency: currency,
                active: true
            }
        );

        emit NFTListed(
            listingCounter,
            msg.sender,
            nftContract,
            tokenId,
            price,
            currency
        );
        
        return listingCounter;
    }  


    /**
     * @dev 下架NFT
     * @param listingId 挂单ID
     */
    function delistNFT(uint256 listingId) external {
        Listing storage listing = listings[listingId];
        
        require(listing.active, "Listing not active");
        require(listing.seller == msg.sender, "Not the seller");
        
        listing.active = false;
        
        emit NFTDelisted(listingId);
    }


    function buyNFTWithETH (Listing storage item) 
        internal
    {
        require(msg.value >= item.price, "insufficient ETH");
        // 计算手续费
        uint256 fee = (item.price * platformFee) / 10000;
        // 计算卖家收益
        uint256 sellerAmount = item.price - fee;
        (bool successSeller, ) = item.seller.call{value: sellerAmount}("");
        require(successSeller, "Transfer to seller failed");
        
        (bool successFee, ) = feeRecipient.call{value: fee}("");
        require(successFee, "Transfer fee failed");
        
        // 退还多余资金
        if (msg.value > item.price) {
            (bool successRefund, ) = msg.sender.call{
                value: msg.value - item.price
            }("");
            require(successRefund, "Refund failed");
        }
    }

    function buyNFTWithERC20 (Listing storage item, address tokenAddr) 
        internal
    {
        IERC20 token = IERC20(tokenAddr);
        require(tokenAddr != address(0), "tokenAddr is zero");

        // ERC20 支付时，不应该携带 ETH
        uint256 price = item.price;
        require(msg.value == 0, "ERC20: no ETH");
        require(token.allowance(msg.sender, address(this)) >= price, "allowance is insufficient");
        require(token.balanceOf(msg.sender) >= price, "balance is insufficient");


        // 计算手续费 & 卖家收益
        
        uint256 fee = (price * platformFee) / 10000;
        uint256 sellerAmount = price - fee;

        if (fee > 0) {
            require(token.transferFrom(msg.sender, feeRecipient, fee), "fee transfer failed");
        }

        if (sellerAmount > 0) {
            require(token.transferFrom(msg.sender, item.seller, sellerAmount), "seller transfer failed");
        }
    }

    function buyNFT (uint listingId) 
        public
        payable
        nonReentrant
    {   
        Listing storage item = listings[listingId];
        string memory curr = item.currency;
        require(item.active, "not active");
        require(allowedCurrency[curr]);
        item.active = false; // 先锁单
  

        if (currencyContractMappings[curr] == address(0)) {
            buyNFTWithETH(item) ;
        } else {
            buyNFTWithERC20(item, currencyContractMappings[curr]);
        }
        // 转移NFT
        IERC721(item.nftContract).safeTransferFrom(
            item.seller,
            msg.sender,
            item.tokenId
        );
        emit NFTSold(listingId, msg.sender, item.seller, item.price, item.currency);
    }


    function createAuction(
        address nftContract,
        uint tokenId,
        uint startPrice,
        uint durationHours,
        string calldata currency
    ) external returns (uint) {
        require(allowedCurrency[currency], "invalid currency");
        require(startPrice > 0, "auction price needs > 0");
        require(durationHours >= 1, "Duration must be at least 1 hour");
        require(nftContract != address(0), "Invalid NFT contract");

        IERC721 nft = IERC721(nftContract);
        require(nft.ownerOf(tokenId) == msg.sender, "Not the owner");

        require(
            nft.getApproved(tokenId) == address(this) ||
            nft.isApprovedForAll(msg.sender, address(this)),
            "Marketplace not approved"
        );

        nft.safeTransferFrom(msg.sender, address(this), tokenId);

        auctionCounter++;
        auctions[auctionCounter] = Auction({
            seller: msg.sender,
            nftContract: nftContract,
            tokenId: tokenId,
            startPrice: startPrice,
            highestBid: 0,
            highestBidder: address(0),
            endTime: block.timestamp + (durationHours * 1 hours),
            active: true,
            currency: currency
        });

        emit AuctionCreated(
            auctionCounter,
            msg.sender,
            nftContract,
            tokenId,
            startPrice,
            currency,
            auctions[auctionCounter].endTime
        );

        return auctionCounter;
    }


    function placeBid(uint auctionId, uint tokenAmount) external payable {
        Auction storage auction = auctions[auctionId];

        require(auction.active, "Auction not active");
        require(block.timestamp < auction.endTime, "Auction ended");
        require(msg.sender != auction.seller, "Seller cannot bid");

        uint256 minBid = (auction.highestBid == 0)
            ? auction.startPrice
            : auction.highestBid + (auction.highestBid * 5 / 100);

        string memory curr = auction.currency;
        address tokenAddress = currencyContractMappings[curr];

        uint256 bidAmount;

        if (tokenAddress == address(0)) {
            // ETH bid
            require(msg.value >= minBid, "Bid too low");
            bidAmount = msg.value;

            // 把旧最高价记到待退款里
            if (auction.highestBidder != address(0)) {
                pendingReturns[auctionId][auction.highestBidder] += auction.highestBid;
            }

            auction.highestBid = bidAmount;
            auction.highestBidder = msg.sender;
        } else {
            // ERC20 bid
            require(msg.value == 0, "ERC20 bid: no ETH");
            require(tokenAmount >= minBid, "Bid too low");
            bidAmount = tokenAmount;

            IERC20 token = IERC20(tokenAddress);
            require(token.allowance(msg.sender, address(this)) >= bidAmount, "allowance insufficient");
            require(token.balanceOf(msg.sender) >= bidAmount, "balance insufficient");

            require(token.transferFrom(msg.sender, address(this), bidAmount), "transfer failed");

            if (auction.highestBidder != address(0)) {
                pendingReturns[auctionId][auction.highestBidder] += auction.highestBid;
            }

            auction.highestBid = bidAmount;
            auction.highestBidder = msg.sender;
        }

        emit BidPlaced(auctionId, msg.sender, bidAmount, curr);
    }

    /**
     * @dev 提取出价退款
     * @param auctionId 拍卖ID
     * @notice 被超越的出价者可以提取他们的资金
     */
    function withdrawBid(uint256 auctionId) external nonReentrant {
        uint256 amount = pendingReturns[auctionId][msg.sender];
        require(amount > 0, "No pending return");

        pendingReturns[auctionId][msg.sender] = 0;

        string memory currency = auctions[auctionId].currency;
        address tokenAddress = currencyContractMappings[currency];

        if (tokenAddress == address(0)) {
            (bool success, ) = msg.sender.call{value: amount}("");
            require(success, "ETH refund failed");
        } else {
            IERC20 token = IERC20(tokenAddress);
            require(token.transfer(msg.sender, amount), "ERC20 refund failed");
        }
        emit WithdrawCompleted(auctionId, msg.sender, amount, currency);
    }


    /**
     * @dev 结束拍卖
     * @param auctionId 拍卖ID
     * @notice 任何人都可以在拍卖结束后调用此函数进行结算
     */
    function endAuction (uint auctionId)
        external
        nonReentrant
    {
        Auction storage auction = auctions[auctionId];
        
        require(auction.active, "Auction is not activated");
        require(block.timestamp >= auction.endTime, "Auction is not ended");

        auction.active = false;

        address winner = auction.highestBidder;
        string memory currency = auction.currency;
        address nftContract = auction.nftContract;
        uint tokenId = auction.tokenId;
        address seller = auction.seller;
        uint highestBid = auction.highestBid;

        //没人来拍卖
        if (winner == address(0)) {
            IERC721(nftContract).safeTransferFrom(address(this), seller, tokenId);
            emit AuctionEnded(auctionId, address(0), 0, currency);
        } 

        else {
            // 转移NFT
            IERC721(nftContract).safeTransferFrom(
                address(this),
                auction.highestBidder,
                tokenId
            );

            uint fee = (highestBid * platformFee) / 10000;
            uint sellerAmount = highestBid - fee;
            address currencyAddress = currencyContractMappings[currency];

            // eth
            if (currencyAddress == address(0)) {
                require(address(this).balance >= highestBid, "Insufficient ETH in contract");

                (bool okFee, ) = feeRecipient.call{value: fee}("");
                require(okFee, "fee transfer failed");

                (bool okSeller, ) = seller.call{value: sellerAmount}("");
                require(okSeller, "seller transfer failed");
            }
            //ERC20
            else {
                IERC20 erc20 = IERC20(currencyAddress);
                require(erc20.transfer(seller, sellerAmount), "sell amount transfer failed");
                require(erc20.transfer(feeRecipient, fee), "fee amount transfer failed");
            }
            emit AuctionEnded(
                auctionId,
                auction.highestBidder,
                highestBid,
                currency
            );
        }
    }     

    /**
     * 添加新的token币种
     */
    function addToken(string calldata currencyId, address currencyAddress)
        external 
    {
        require(msg.sender == owner, "must set by owner");
        require(currencyAddress != address(0), "zero address");

        // 至少有个totalSupply方法
        try IERC20(currencyAddress).totalSupply() returns (uint256) {

        } catch {
            revert("not ERC20-compatible");
        }

        allowedCurrency[currencyId] = true;
        currencyContractMappings[currencyId] = currencyAddress;
    }

    /**
     * @dev 设置平台手续费
     * @param newFee 新的手续费（基点）
     * @notice 只有手续费接收地址可以调用
     */
    function setPlatformFee(uint256 newFee) external {
        require(msg.sender == owner, "Not fee recipient");
        require(newFee <= 1000, "Fee too high"); // 最大10%
        platformFee = newFee;
    }
    
    /**
     * @dev 更新手续费接收地址
     * @param newRecipient 新的接收地址
     * @notice 只有当前手续费接收地址可以调用
     */
    function updateFeeRecipient(address newRecipient) external {
        require(msg.sender == owner, "Not fee recipient");
        require(newRecipient != address(0), "Invalid address");
        feeRecipient = newRecipient;
    }
}
