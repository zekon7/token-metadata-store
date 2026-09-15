# Deployment checklist

- Confirm the target chain supports Solidity 0.8.20 or newer.
- Decide the initial owner. Use a multisig for production deployments.
- Compile the contract with `solc --bin --abi src/TokenMetadataStore.sol`.
- Compare the generated ABI with `src/TokenMetadataStore.abi.json` when present.
- Deploy with the chosen owner address as the constructor argument.
- Verify the source on the block explorer using the compiler version and optimizer settings.
- Call `owner()` and confirm it matches the expected admin address.
- Write one test URI with `setURI` and read it back with `tokenURI`.
- Check `knownTokenCount()` after the first write and after a clear.
- Confirm `MAX_URI_LENGTH` and `MAX_BATCH_SIZE` fit the application limits.
- Transfer ownership only after the new owner has been tested.
- Renouncing ownership is irreversible; use it only when writes should stop forever.
