// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.33;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/Address.sol";

contract MyNFT is ERC721, ERC721URIStorage, Ownable{

    uint private _tokenIdCounter;
    uint public MAX_SUPPLY;
    uint public mintPrice;
    address public contractOwner;

    constructor(uint maxSupply) 
    ERC721("MyNFT", "MNFT")
    Ownable(msg.sender)
    {
        contractOwner = msg.sender;
        MAX_SUPPLY = maxSupply;
    }

    /**
     * @dev NFT铸造事件
     * @param minter 铸造者地址
     * @param tokenId 新创建的Token ID
     * @param uri 元数据URI
     */
    event NFTMinted(
        address indexed minter, 
        uint256 indexed tokenId, 
        string uri
    );

    function supportsInterface(bytes4 interfaceId) 
        public 
        view 
        virtual 
        override(ERC721, ERC721URIStorage) 
        returns (bool)  
    {
        return super.supportsInterface(interfaceId);
    }
    

    function tokenURI(uint256 tokenId) 
        public
        view 
        virtual 
        override(ERC721, ERC721URIStorage) 
        returns (string memory) 
    {
        return super.tokenURI(tokenId);
    }

    

    function mint(string calldata uri) 
        public 
        payable
        returns (uint) 
    {
        require(_tokenIdCounter < MAX_SUPPLY, "Max supply reached");
        require(msg.value >= mintPrice, "Insufficient payment");

        _tokenIdCounter++;
        uint newTokenId = _tokenIdCounter;

        // 安全铸造NFT
        _safeMint(msg.sender, newTokenId);
        
        // 设置元数据URI
        _setTokenURI(newTokenId, uri);
        
        // 触发事件
        emit NFTMinted(msg.sender, newTokenId, uri);

        return newTokenId;
    }

    /**
     * @dev 提取铸造费用
     * @notice 只有合约所有者可以调用
     */
    function withdraw() public onlyOwner {
        uint256 balance = address(this).balance;
        require(balance > 0, "No balance to withdraw");
        Address.sendValue(payable(contractOwner), balance);
    }
    
    /**
     * @dev 设置铸造价格
     * @param newPrice 新的铸造价格（wei）
     * @notice 只有合约所有者可以调用
     */
    function setMintPrice(uint256 newPrice) public onlyOwner {
        mintPrice = newPrice;
    }
}