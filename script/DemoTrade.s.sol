// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

import "../src/NFTMarketPlace/NFTMarketPlace.sol";
import "../src/token/MyNFT.sol";

contract DemoTrade is Script {
    function run() external {
        // 已部署合约地址（从你 Deploy 输出里抄过来放到 .env）
        address marketAddr = vm.envAddress("MARKET_ADDR");
        address nftAddr = vm.envAddress("NFT_ADDR");

        // 两个测试账户私钥（anvil 给的）
        uint256 sellerPk = vm.envUint("SELLER_PK");
        uint256 buyerPk  = vm.envUint("BUYER_PK");

        NFTMarketplace mkt = NFTMarketplace(marketAddr);
        MyNFT nft = MyNFT(nftAddr);

        address seller = vm.addr(sellerPk);
        address buyer  = vm.addr(buyerPk);

        console2.log("seller:", seller);
        console2.log("buyer :", buyer);

        // 1) seller mint NFT
        vm.startBroadcast(sellerPk);
        uint256 tokenId = nft.mint("ipfs://demo-1");
        console2.log("mint tokenId:", tokenId);

        // 2) approve marketplace
        nft.approve(marketAddr, tokenId);

        // 3) list NFT for 1 ETH
        uint256 listingId = mkt.listNFT(nftAddr, tokenId, 1 ether, "ETH");
        console2.log("listingId:", listingId);
        vm.stopBroadcast();

        // 4) buyer buy with 1 ETH
        vm.startBroadcast(buyerPk);
        mkt.buyNFT{value: 1 ether}(listingId);
        vm.stopBroadcast();

        // 5) check owner
        address newOwner = nft.ownerOf(tokenId);
        console2.log("owner after buy:", newOwner);
    }
}