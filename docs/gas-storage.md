# Gas and storage notes

The store keeps one `MetadataRecord` per token id. A record contains a dynamic `string`, a `uint64` timestamp, and a `uint64` version. The mapping is sparse, so writing a new id costs more than updating an existing one because it adds a new storage slot set and an entry in `_knownIds`.

## Write costs

- First write for a token id: new mapping slot, new index entry, new array length, and URI bytes.
- Repeat write for the same id: overwrites the URI string and bumps version; no new id index.
- Clear: deletes the record and swaps the last known id into the removed position.
- Batch writes share transaction overhead but do not reduce per-id storage costs.

## URI bounds

`MAX_URI_LENGTH` is 2048 bytes. The check runs before any state change, so oversized values revert without consuming a new id slot.

## Read helpers

`tokenURI` returns one string. `metadata` returns URI, version, and timestamp in one call. `tokenURIBatch` is capped at `MAX_BATCH_SIZE` to keep call data and return size predictable.

## Index maintenance

`_knownIds` is an unordered set. Removing an id swaps the last element into the removed slot and pops the tail. This keeps removals O(1) and makes `knownTokenIds` order unstable after a clear.
