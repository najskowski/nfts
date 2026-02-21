// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.33;

import { IERC721, IERC721TokenReceiver } from "forge-std/interfaces/IERC721.sol";
import { ReentrancyGuard } from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @author https://github.com/najskowski
contract Marketplace is IERC721TokenReceiver, ReentrancyGuard {

    // ----- Events ----------------------------------------------

    event ListingCreated(uint256 indexed id, address indexed nft, uint256 tokenId, uint256 price, address indexed listedBy);    
    event ListingDeleted(uint256 indexed listingId);
    event NftPurchased(uint256 indexed listingId, uint256 price, address indexed buyer);
    event BuyOfferSent(uint256 indexed listingId, uint256 newPrice, address offeredBy);
    event BuyOfferCancelled(uint256 indexed listingId, address indexed cancelledBy);

    // ----- Errors ----------------------------------------------

    error Unauthorized();
    error InvalidMsgValue(uint256 expected, uint256 sent);
    error EtherTransferFailed();
    error InvalidPrice();
    error ListingDoesNotExist();
    error OfferNotFound();

    // ----- Structs ----------------------------------------------

    struct Offer {
        address offeredBy;
        uint256 price;
    }

    struct Listing {
        address listedBy;
        address nft;
        uint256 tokenId;
        uint256 price;
    }

    // ----- State ----------------------------------------------

    mapping(uint256 => Listing) public listings;
    /// @notice Maps listing.id -> user -> offered price
    mapping(uint256 => mapping(address => uint256)) public buyOffers;
    uint256 private lastListingId;

    // ----- ERC-721 Receiver ----------------------------------------------

    function onERC721Received(address, address, uint256, bytes calldata) external pure override returns (bytes4) {
        return IERC721TokenReceiver.onERC721Received.selector;
    }

    // ----- Listing - Management ----------------------------------------------

    /// @notice Creates a listing for an NFT
    function createListing(address _nft, uint256 _tokenId, uint256 _price) external returns (uint256 listingId) {
        if (_price == 0)
            revert InvalidPrice();

        IERC721(_nft).safeTransferFrom(msg.sender, address(this), _tokenId);
        // ^ reverts if something goes wrong

        listingId = lastListingId++;
        listings[listingId] = Listing({
            listedBy: msg.sender,
            nft: _nft,
            tokenId: _tokenId,
            price: _price
        });

        emit ListingCreated(listingId, _nft, _tokenId, _price, msg.sender);
    }

    /// @notice Deletes a listing and returns the NFT to the lister
    function deleteListing(uint256 _listingId) external nonReentrant {
        Listing storage listing = listings[_listingId];

        if (listing.listedBy == address(0))
            revert ListingDoesNotExist();
        if (listing.listedBy != msg.sender)
            revert Unauthorized();

        address nft = listing.nft;
        uint256 tokenId = listing.tokenId;
        delete listings[_listingId];

        IERC721(nft).safeTransferFrom(address(this), msg.sender, tokenId);

        emit ListingDeleted(_listingId);
    }

    /// @notice Allows a user to purchase listed NFT
    function buy(uint256 _listingId) external payable nonReentrant {
        Listing storage listing = listings[_listingId];
        if (listing.listedBy == address(0)) revert ListingDoesNotExist();
        if (listing.listedBy == msg.sender) revert Unauthorized();
        if (listing.price != msg.value) revert InvalidMsgValue(listing.price, msg.value);

        address seller = listing.listedBy;
        address nft = listing.nft;
        uint256 tokenId = listing.tokenId;

        delete listings[_listingId];

        IERC721(nft).transferFrom(address(this), msg.sender, tokenId);

        (bool success, ) = seller.call{ value: msg.value }("");
        if (!success)
            revert EtherTransferFailed();

        emit NftPurchased(_listingId, msg.value, msg.sender);
    }

    // ----- Buy offers ----------------------------------------------

    /// @notice Send buy offer for lower price for specified listing
    function sendBuyOffer(uint256 _listingId) external payable nonReentrant {
        if (listings[_listingId].listedBy == address(0))
            revert ListingDoesNotExist();
        if (listings[_listingId].listedBy == msg.sender)
            revert Unauthorized();
        if (msg.value == 0)
            revert InvalidPrice();

        uint256 existingBuyOffer = buyOffers[_listingId][msg.sender];
        buyOffers[_listingId][msg.sender] = msg.value;
        if (existingBuyOffer != 0) {
            (bool success, ) = msg.sender.call{ value: existingBuyOffer }("");
            if(!success)
                revert EtherTransferFailed();
        }

        emit BuyOfferSent(_listingId, msg.value, msg.sender);
    }

    /// @notice Cancels buy offer of sender
    function cancelBuyOffer(uint256 _listingId) external nonReentrant {
        uint256 price = buyOffers[_listingId][msg.sender];
        if (price == 0)
            revert OfferNotFound();

        buyOffers[_listingId][msg.sender] = 0;

        (bool success, ) = msg.sender.call{ value: price }("");
        if (!success)
            revert EtherTransferFailed();
            
        emit BuyOfferCancelled(_listingId, msg.sender);
    }

    /// @notice Accpets specified buy offer for listing
    function acceptBuyOffer(uint256 _listingId, address _offerer) external nonReentrant {
        Listing storage listing = listings[_listingId];
        if (listing.listedBy == address(0))
            revert ListingDoesNotExist();
        if (listing.listedBy != msg.sender)
            revert Unauthorized();
        
        uint256 price = buyOffers[_listingId][_offerer];
        if (price == 0)
            revert OfferNotFound();

        address nft = listing.nft;
        uint256 tokenId = listing.tokenId;

        buyOffers[_listingId][_offerer] = 0;
        delete listings[_listingId];

        IERC721(nft).safeTransferFrom(address(this), _offerer, tokenId);

        (bool success, ) = msg.sender.call{ value: price }("");
        if (!success)
            revert EtherTransferFailed();

        emit NftPurchased(_listingId, price, _offerer);
    }

    // ----- Views ----------------------------------------------

    /// @notice Returns specified listing
    function getListing(uint256 _listingId) external view returns (Listing memory) {
        return listings[_listingId];
    }

    /// @notice Returns specified buy offer
    function getBuyOffer(uint256 _listingId, address _offerer) external view returns (uint256) {
        return buyOffers[_listingId][_offerer];
    }

}