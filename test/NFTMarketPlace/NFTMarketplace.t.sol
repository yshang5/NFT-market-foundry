// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";

import "../../src/NFTMarketPlace/NFTMarketPlace.sol";
import "../../src/token/MyNFT.sol";
import "../../src/token/MyToken.sol";

contract NFTMarketplaceTest is Test {
    NFTMarketplace mkt;
    MyNFT nft;
    MyToken token;

    address seller;
    address buyer;
    address feeRecipient;

    address bidder1;
    address bidder2;

    function setUp() public {
        seller = makeAddr("seller");
        buyer = makeAddr("buyer");
        feeRecipient = makeAddr("feeRecipient");

        mkt = new NFTMarketplace(feeRecipient);
        nft = new MyNFT(10);
        token = new MyToken();

        token.transfer(buyer, 10 * 10 ** 18);
        mkt.addToken("MTK", address(token));

        // 给 buyer 一点 ETH
        vm.deal(buyer, 10 ether);

        // seller mint 一个 NFT
        vm.prank(seller);
        uint256 tokenId = nft.mint("ipfs://nft-1");

        // seller 授权 marketplace
        vm.prank(seller);
        nft.approve(address(mkt), tokenId);

        bidder1 = makeAddr("bidder1");
        bidder2 = makeAddr("bidder2");
        vm.deal(bidder1, 10 ether);
        vm.deal(bidder2, 10 ether);
    }

    function _mintAndApproveAuctionNFT() internal returns (uint256 tid) {
        vm.prank(seller);
        tid = nft.mint("ipfs://auction-1");

        vm.prank(seller);
        nft.approve(address(mkt), tid);
    }

    function test_list_and_buy_with_eth() public {
        // seller 上架
        vm.prank(seller);
        uint256 listingId = mkt.listNFT(address(nft), 1, 1 ether, "ETH"); 

        // buyer 购买
        vm.prank(buyer);
        mkt.buyNFT{value: 1 ether}(listingId);

        // NFT 到 buyer 手里
        assertEq(nft.ownerOf(1), buyer);
    }

    function test_buy_with_eth_splits_fee_correctly() public {
        uint256 tokenId = 1;
        uint256 price = 1 ether;

        // seller 上架
        vm.prank(seller);
        uint256 listingId = mkt.listNFT(address(nft), tokenId, price, "ETH");

        uint256 sellerBefore = seller.balance;
        uint256 feeBefore = feeRecipient.balance;

        vm.prank(buyer);
        mkt.buyNFT{value: price}(listingId);

        uint256 fee = (price * mkt.platformFee()) / 10000; // 250 -> 2.5%
        uint256 sellerAmount = price - fee;

        assertEq(feeRecipient.balance - feeBefore, fee);
        assertEq(seller.balance - sellerBefore, sellerAmount);
        assertEq(nft.ownerOf(tokenId), buyer);
    }

    function test_buy_with_my_token() public {
        uint256 feeBefore = token.balanceOf(feeRecipient);
        uint256 sellerBefore = token.balanceOf(seller);

        uint256 price = 3 * 10 ** 18;

        vm.prank(seller);
        uint256 listingId = mkt.listNFT(address(nft), 1, price, "MTK");

        vm.prank(buyer);
        token.approve(address(mkt), price);

        vm.prank(buyer);
        mkt.buyNFT(listingId);

        uint256 fee = (price * mkt.platformFee()) / 10000;
        uint256 sellerAmount = price - fee;

        assertEq(token.balanceOf(feeRecipient) - feeBefore, fee);
        assertEq(token.balanceOf(seller) - sellerBefore, sellerAmount);
        assertEq(nft.ownerOf(1), buyer);
    }

    function test_auction_eth_singleBidder_endAuction() public {
        uint256 tid = _mintAndApproveAuctionNFT();

        // 1) seller 创建拍卖（ETH）
        vm.prank(seller);
        uint256 auctionId = mkt.createAuction(address(nft), tid, 1 ether, 1, "ETH");

        // NFT 应该已经托管到市场合约
        assertEq(nft.ownerOf(tid), address(mkt));

        // 2) bidder1 出价 2 ether
        vm.prank(bidder1);
        mkt.placeBid{value: 2 ether}(auctionId, 0);

        // 3) 时间快进到拍卖结束后
        vm.warp(block.timestamp + 1 hours + 1);

        uint256 sellerBefore = seller.balance;
        uint256 feeBefore = feeRecipient.balance;

        // 4) 结束拍卖
        mkt.endAuction(auctionId);

        // 5) NFT 给赢家
        assertEq(nft.ownerOf(tid), bidder1);

        // 6) 资金分账正确
        uint256 price = 2 ether;
        uint256 fee = (price * mkt.platformFee()) / 10000;
        uint256 sellerAmount = price - fee;

        assertEq(feeRecipient.balance - feeBefore, fee);
        assertEq(seller.balance - sellerBefore, sellerAmount);
    }
}