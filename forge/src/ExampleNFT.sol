// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.33;

import { ERC721 } from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import { Ownable } from "@openzeppelin/contracts/access/Ownable.sol";

contract ExampleNFT is ERC721, Ownable {

    constructor() ERC721("ExampleNFT", "XMPL") Ownable(msg.sender) {}

    function safeMint(address to, uint256 tokenId) public onlyOwner {
        _safeMint(to, tokenId);
    }

}