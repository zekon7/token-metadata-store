# token-metadata-store

A small Solidity contract for owner-controlled token URI storage. Each token id keeps its latest URI, version, and update timestamp; batch writes are capped at 50 ids.

python3 scripts/compile_abi.py src/TokenMetadataStore.sol

The helper compiles the contract with solc and writes ABI and bytecode beside the source. The contract has no imports, so plain solc also works.

URIs are stored in a mapping keyed by token id, with a compact id index for enumeration and batch reads. Ownership can be transferred or renounced by the current owner.

Known ids can be read with knownTokenIds() and knownTokenCount(). Call setURI(id, uri) from the owner account to write a new value.
