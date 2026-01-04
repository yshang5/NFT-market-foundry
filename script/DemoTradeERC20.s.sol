// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

import "../src/NFTMarketPlace/NFTMarketPlace.sol";
import "../src/token/MyNFT.sol";
import "../src/token/MyToken.sol";

contract DemoTradeERC20 is Script {
    function run() external {

        address marketAddr = vm.envAddress("MARKET_ADDR");
        address nftAddr    = vm.envAddress("NFT_ADDR");
        address tokenAddr  = vm.envAddress("TOKEN_ADDR");

        uint256 sellerPk = vm.envUint("SELLER_PK");
        uint256 buyerPk  = vm.envUint("BUYER_PK");

        NFTMarketplace mkt = NFTMarketplace(marketAddr);
        MyNFT nft = MyNFT(nftAddr);
        MyToken token = MyToken(tokenAddr);

        address seller = vm.addr(sellerPk);
        address buyer  = vm.addr(buyerPk);

        console2.log("seller:", seller);
        console2.log("buyer :", buyer);

        // -------- seller: mint + approve nft + list with MTK ----------
        vm.startBroadcast(sellerPk);

        // 1) mint NFT
        uint256 tokenId = nft.mint("ipfs://demo-erc20-1");
        console2.log("mint tokenId:", tokenId);

        // 2) approve marketplace to transfer NFT
        nft.approve(marketAddr, tokenId);

        // 3) list NFT priced in MTK
        uint256 price = 3 * 1e18; // 3 MTK
        uint256 listingId = mkt.listNFT(nftAddr, tokenId, price, "MTK");
        console2.log("listingId:", listingId);

        // 4) give buyer enough MTK
        token.transfer(buyer, 10 * 1e18);

        vm.stopBroadcast();

        // -------- buyer: approve token + buy ----------
        vm.startBroadcast(buyerPk);

        // 5) approve marketplace to spend buyer's MTK
        token.approve(marketAddr, price);

        // 6) buy (ERC20 branch requires msg.value == 0)
        mkt.buyNFT(listingId);

        vm.stopBroadcast();

        // -------- check ----------
        console2.log("owner after buy:", nft.ownerOf(tokenId));
        console2.log("buyer MTK balance:", token.balanceOf(buyer));
    }
}