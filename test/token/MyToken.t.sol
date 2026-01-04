// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../../src/token/MyToken.sol";

contract MyTokenTest is Test {
    MyToken token;

    address alice;
    address bob;

    function setUp() public {
        token = new MyToken();
        alice = makeAddr("alice");
        bob = makeAddr("bob");
    }

    function test_initialSupply_mintedToDeployer() public {
        uint256 expected = 1_000_000 * 10 ** token.decimals();
        assertEq(token.totalSupply(), expected);
        assertEq(token.balanceOf(address(this)), expected); // 部署者就是测试合约
    }

    function test_transfer() public {
        // 先转一点给 alice
        token.transfer(alice, 100);

        assertEq(token.balanceOf(alice), 100);
        assertEq(token.balanceOf(address(this)), token.totalSupply() - 100);

        // alice 再转给 bob
        vm.prank(alice);
        token.transfer(bob, 40);

        assertEq(token.balanceOf(bob), 40);
        assertEq(token.balanceOf(alice), 60);
    }

    function test_approve_and_transferFrom() public {
        // 给 alice 一点币
        token.transfer(alice, 200);

        // alice 授权给 bob 可花 50
        vm.prank(alice);
        token.approve(bob, 50);

        assertEq(token.allowance(alice, bob), 50);

        // bob 作为 spender，把 alice 的 30 转走给自己
        vm.prank(bob);
        token.transferFrom(alice, bob, 30);

        assertEq(token.balanceOf(bob), 30);
        assertEq(token.balanceOf(alice), 170);
        assertEq(token.allowance(alice, bob), 20); // 50 - 30
    }
}