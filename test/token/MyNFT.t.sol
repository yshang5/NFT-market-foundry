// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../../src/token/MyNFT.sol";

contract MyNFTTest is Test {
    MyNFT nft;

    function setUp() public {
        nft = new MyNFT(10);
    }

    function test_basicInfo() public {
        assertEq(nft.name(), "MyNFT");
        assertEq(nft.symbol(), "MNFT");
    }

    function test_mint_increasesSupply_and_setsOwner() public {
        address alice = makeAddr("alice");

        vm.prank(alice);
        nft.mint("ipfs://demo-1");

        assertEq(nft.ownerOf(1), alice);
        assertEq(nft.tokenURI(1), "ipfs://demo-1");
    }

    function test_mint_respectsMaxSupply() public {
        address alice = makeAddr("alice");

        for (uint i = 0; i < 10; i++) {
            vm.prank(alice);
            nft.mint(string(abi.encodePacked("ipfs://", vm.toString(i))));
        }

        vm.prank(alice);
        vm.expectRevert("Max supply reached");
        nft.mint("ipfs://overflow");
    }
}