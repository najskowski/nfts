import { beforeAll, describe, expect, it, test } from "bun:test";
import {
	createPublicClient,
	createWalletClient,
	decodeFunctionResult,
	type Hex,
	http,
	parseEther,
} from "viem";
import { privateKeyToAccount } from "viem/accounts";
import { anvil } from "viem/chains";

import MarketplaceContract from "../forge/out/Marketplace.sol/Marketplace.json";
import ExampleNftContract from "../forge/out/ExampleNFT.sol/ExampleNFT.json";

// ----- Setup ----------------------------------------------

const ACCOUNTS = {
	deployer: privateKeyToAccount(
		"0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80",
	),
	seller: privateKeyToAccount(
		"0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d",
	),
	buyer: privateKeyToAccount(
		"0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a",
	),
};

const publicClient = createPublicClient({
	chain: anvil,
	transport: http(),
});

const walletClient = (account: keyof typeof ACCOUNTS) => {
	return createWalletClient({
		account: ACCOUNTS[account],
		chain: anvil,
		transport: http(),
	});
};

const deployMainContract = async () => {
	const hash: Hex = await walletClient("deployer").deployContract({
		abi: MarketplaceContract.abi,
		bytecode: MarketplaceContract.bytecode.object as Hex,
	});
	const receipt = await publicClient.waitForTransactionReceipt({ hash });
	if (!receipt.contractAddress)
		throw new Error("Main contract deployment failed");
	return receipt.contractAddress;
};

const deployNft = async () => {
	const hash: Hex = await walletClient("deployer").deployContract({
		abi: ExampleNftContract.abi,
		bytecode: ExampleNftContract.bytecode.object as Hex,
	});
	const receipt = await publicClient.waitForTransactionReceipt({ hash });
	if (!receipt.contractAddress)
		throw new Error("NFT contract deployment failed");
	return receipt.contractAddress;
};

let marketplace: Hex;
let nft: Hex;

beforeAll(async () => {
	marketplace = await deployMainContract();
	nft = await deployNft();
});

// ----- Tests ----------------------------------------------

const PRICE = parseEther("1");

test("mint NFT to seller", async () => {
	for (let i = 0; i < 10; i++) {
		const { request } = await publicClient.simulateContract({
			address: nft,
			abi: ExampleNftContract.abi,
			functionName: "safeMint",
			args: [ACCOUNTS.seller.address, i],
			account: ACCOUNTS.deployer,
		});
		await walletClient("deployer").writeContract(request);
	}
});

let listingId = 0;

describe("create listing", () => {
	const TOKEN_ID = 0;
	it("approve NFT", async () => {
		const { request: approveRequest } = await publicClient.simulateContract({
			address: nft,
			abi: ExampleNftContract.abi,
			functionName: "approve",
			args: [marketplace, TOKEN_ID],
			account: ACCOUNTS.seller,
		});
		await walletClient("seller").writeContract(approveRequest);
	});
	it("create listing", async () => {
		const { request: createListingRequest, result } =
			await publicClient.simulateContract({
				address: marketplace,
				abi: MarketplaceContract.abi,
				functionName: "createListing",
				args: [nft, TOKEN_ID, PRICE],
				account: ACCOUNTS.seller,
			});
		await walletClient("seller").writeContract(createListingRequest);
		expect(Number(result)).toBe(0);
		listingId = Number(result);
	});
});

describe("buying NFT", () => {
	it.failing("can't buy as seller", async () => {
		const { request: buyRequest } = await publicClient.simulateContract({
			address: marketplace,
			abi: MarketplaceContract.abi,
			functionName: "buy",
			args: [listingId],
			account: ACCOUNTS.seller,
			value: PRICE,
		});
		await walletClient("seller").writeContract(buyRequest);
	});
	it("can buy as valid buyer", async () => {
		const { request: buyRequest } = await publicClient.simulateContract({
			address: marketplace,
			abi: MarketplaceContract.abi,
			functionName: "buy",
			args: [listingId],
			account: ACCOUNTS.buyer,
			value: PRICE,
		});
		await walletClient("buyer").writeContract(buyRequest);
	});
});

describe("buy offers", async () => {
	let _listingId: number = 1;
	it("create new listing", async () => {
		const TOKEN_ID = 1;
		const { request: approveRequest } = await publicClient.simulateContract({
			address: nft,
			abi: ExampleNftContract.abi,
			functionName: "approve",
			args: [marketplace, TOKEN_ID],
			account: ACCOUNTS.seller,
		});
		await walletClient("seller").writeContract(approveRequest);
		const { request: createListingRequest, result } =
			await publicClient.simulateContract({
				address: marketplace,
				abi: MarketplaceContract.abi,
				functionName: "createListing",
				args: [nft, TOKEN_ID, parseEther("1")],
				account: ACCOUNTS.seller,
			});
		await walletClient("seller").writeContract(createListingRequest);
		expect(Number(result)).toBe(1);
		_listingId = Number(result);
	});
	it("send buy offer", async () => {
		const { request: buyOfferRequest } = await publicClient.simulateContract({
			address: marketplace,
			abi: MarketplaceContract.abi,
			functionName: "sendBuyOffer",
			args: [_listingId],
			value: parseEther("0.5"),
			account: ACCOUNTS.buyer,
		});
		await walletClient("buyer").writeContract(buyOfferRequest);
	});
	it("accept buy offer", async () => {
		const { request: acceptBuyOfferRequest } =
			await publicClient.simulateContract({
				address: marketplace,
				abi: MarketplaceContract.abi,
				functionName: "acceptBuyOffer",
				args: [_listingId, ACCOUNTS.buyer.address],
				account: ACCOUNTS.seller,
			});
		await walletClient("seller").writeContract(acceptBuyOfferRequest);
	});
});
