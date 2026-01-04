// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.33;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract MyToken is ERC20{
    constructor() ERC20("My Token", "MTK") {
        // 初始发行 1,000,000 个代币（18 位小数）
        _mint(msg.sender, 1_000_000 * 10 ** decimals());
    }
}
