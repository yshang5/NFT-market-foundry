// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

import "../src/NFTMarketPlace/NFTMarketPlace.sol";
import "../src/token/MyNFT.sol";
import "../src/token/MyToken.sol";

contract Deploy is Script {
    function run() external {
        // 1) 读取环境变量
        uint256 deployerPk = vm.envUint("DEPLOYER_PK");
        uint256 sellerPk   = vm.envUint("SELLER_PK");
        uint256 buyerPk    = vm.envUint("BUYER_PK");

        address feeRecipient = vm.envAddress("FEE_RECIPIENT");
        uint256 maxSupply    = vm.envUint("NFT_MAX_SUPPLY");

        address deployer = vm.addr(deployerPk);
        address seller   = vm.addr(sellerPk);
        address buyer    = vm.addr(buyerPk);

        console2.log("deployer:", deployer);
        console2.log("seller  :", seller);
        console2.log("buyer   :", buyer);
        console2.log("feeRec  :", feeRecipient);

        // 2) 部署（用 deployer 广播）
        vm.startBroadcast(deployerPk);

        NFTMarketplace mkt = new NFTMarketplace(feeRecipient);
        MyNFT nft = new MyNFT(maxSupply);
        MyToken token = new MyToken();

        // 注册 MTK（注意是 token 地址）
        mkt.addToken("MTK", address(token));

        // 3) 初始化：给 seller/buyer 发点 MTK
        token.transfer(seller, 100 * 1e18);
        token.transfer(buyer, 100 * 1e18);

        // 4) 初始化：给 buyer 发点 ETH（可选，但很实用）
        (bool ok, ) = buyer.call{value: 10 ether}("");
        require(ok, "fund buyer ETH failed");

        vm.stopBroadcast();

        // 5) 打印部署地址（你后续脚本要用）
        console2.log("Marketplace:", address(mkt));
        console2.log("MyNFT      :", address(nft));
        console2.log("MyToken    :", address(token));

        // 6) 顺手验证一下：buyer 的 MTK/ETH
        console2.log("buyer MTK:", token.balanceOf(buyer));
        console2.log("buyer ETH:", buyer.balance);
    }
}