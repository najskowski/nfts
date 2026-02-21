# 🏪 NFT Marketplace

NFT marketplace smart contract written in Solidity. Sellers can list ERC-721 tokens for a fixed price, buyers can purchase directly or submit offers below the asking price, and all parties can manage their positions without trusting a third party.

---

## Features

- **Fixed-price listings** — list any ERC-721 token at a set ETH price
- **Direct purchase** — buy a listed NFT instantly at the asking price
- **Buy offers** — submit a below-ask offer; the seller can accept or ignore it
- **Offer management** — buyers can update or cancel their offers and reclaim ETH at any time
- **Non-custodial** — the contract holds the NFT only for the duration of the listing; all ETH flows directly between parties

---

## Contract Overview

### Core Functions

| Function | Who calls it | Description |
|---|---|---|
| `createListing(nft, tokenId, price)` | Seller | Transfers NFT to contract and creates a listing |
| `deleteListing(listingId)` | Seller | Cancels listing and returns NFT to seller |
| `buy(listingId)` | Buyer | Purchases NFT at the listed price (exact ETH required) |
| `sendBuyOffer(listingId)` | Buyer | Submits an ETH offer below the asking price |
| `cancelBuyOffer(listingId)` | Buyer | Withdraws offer and reclaims ETH |
| `acceptBuyOffer(listingId, offerer)` | Seller | Accepts an offer — sends NFT to offerer, ETH to seller |
| `getListing(listingId)` | Anyone | Returns listing details |
| `getBuyOffer(listingId, offerer)` | Anyone | Returns the ETH amount an address has offered |

### Events

| Event | Emitted when |
|---|---|
| `ListingCreated` | A new listing is created |
| `ListingDeleted` | A listing is cancelled or sold |
| `NftPurchased` | An NFT is sold (direct buy or accepted offer) |
| `BuyOfferSent` | A buy offer is submitted or updated |
| `BuyOfferCancelled` | A buy offer is withdrawn |

### Custom Errors

| Error | Meaning |
|---|---|
| `Unauthorized` | Caller does not have permission for this action |
| `InvalidMsgValue(expected, sent)` | Wrong ETH amount sent |
| `InvalidPrice` | Price or offer amount is zero |
| `ListingDoesNotExist` | Listing ID not found or already sold |
| `OfferNotFound` | No active offer found for caller |
| `EtherTransferFailed` | ETH transfer to recipient reverted |

---

## Security

- **Reentrancy protection** — all state-mutating functions that make ETH transfers use OpenZeppelin's `ReentrancyGuard` (`nonReentrant` modifier)
- **Existence checks** — listing existence is validated before authorization checks to prevent silent no-ops on deleted listings
- **No unbounded loops** — buy offers use a `mapping(listingId => mapping(address => uint256))` instead of arrays, eliminating DoS via unbounded iteration
- **ERC-721 receiver** — contract implements `IERC721TokenReceiver` so `safeTransferFrom` calls succeed

---

## Tech Stack

| Layer | Tool |
|---|---|
| Smart contract | Solidity `^0.8.33` |
| Reentrancy guard | OpenZeppelin `ReentrancyGuard` |
| ERC-721 interface | `forge-std/interfaces/IERC721.sol` |
| Build & test (Solidity) | [Foundry](https://book.getfoundry.sh/) |
| Test suite (TypeScript) | [Bun](https://bun.sh/) + [viem](https://viem.sh/) |
| Local node | [Anvil](https://book.getfoundry.sh/anvil/) |

---

## Getting Started

### Prerequisites

- [Foundry](https://book.getfoundry.sh/getting-started/installation) installed
- [Bun](https://bun.sh/) installed

### Install dependencies

```bash
forge install
bun install
```

### Build

```bash
forge build
```

### Run TypeScript tests (Bun + viem)

In one terminal, start a local Anvil node:

```bash
anvil
```

In another terminal, plug in the compiled bytecode and run:

```bash
# Extract bytecode after building
bun test
```

---

## Test Coverage

The TypeScript test suite covers **27 test cases** across all functions:

- `createListing` — happy path, event args, zero-price rejection, unapproved NFT rejection
- `deleteListing` — NFT return, ownership enforcement, nonexistent listing, event emission
- `buy` — full purchase flow, event, wrong ETH amount, seller self-buy prevention, double-buy prevention
- `sendBuyOffer` — offer storage, offer replacement with refund, event, zero-value rejection, seller self-offer prevention
- `cancelBuyOffer` — ETH refund, offer cleared, event, double-cancel prevention
- `acceptBuyOffer` — full flow, event, non-seller rejection, missing offer, nonexistent listing
- View helpers — zero returns for nonexistent data
- Edge cases — unique listing IDs, offer cancellable after listing deleted

---

## Project Structure

```
├── src/
│   └── Marketplace.sol        # Main contract
│   └── ExampleNFT.sol         # ERC-721 Contract for testing
├── marketplace.test.ts        # Bun + viem TypeScript test suite
├── foundry.toml
└── README.md
```