// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Minimal read interface for the metadata store.
interface ITokenMetadata {
    /// @notice Sets the URI for a token id. Caller must be the contract owner.
    function setURI(uint256 tokenId, string calldata uri) external;

    /// @notice Returns the stored URI for a token id.
    function tokenURI(uint256 tokenId) external view returns (string memory);

    /// @notice Returns whether a token id currently has a URI.
    function hasURI(uint256 tokenId) external view returns (bool);
}

/// @title TokenMetadataStore
/// @notice Owner-controlled storage for token URI strings.
/// @dev The contract is self-contained and has no external imports.
contract TokenMetadataStore is ITokenMetadata {
    /// @notice Maximum accepted URI length in bytes.
    uint256 public constant MAX_URI_LENGTH = 2048;

    /// @notice Maximum number of writes in one batch call.
    uint256 public constant MAX_BATCH_SIZE = 50;

    /// @notice Current contract owner.
    address public owner;

    /// @notice Stored record for each token id.
    struct MetadataRecord {
        string uri;
        uint64 updatedAt;
        uint64 version;
    }

    mapping(uint256 => MetadataRecord) private _records;
    mapping(uint256 => bool) private _hasRecord;
    mapping(uint256 => uint256) private _knownIdIndex;
    uint256[] private _knownIds;

    /// @notice Emitted when ownership changes.
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    /// @notice Emitted when a URI is written.
    event URIUpdated(uint256 indexed tokenId, string uri, uint64 version, address indexed operator);

    /// @notice Emitted when a URI is removed.
    event URICleared(uint256 indexed tokenId, address indexed operator);

    /// @notice Caller is not the owner.
    error NotOwner(address caller);

    /// @notice Zero address supplied where it is not allowed.
    error ZeroAddress();

    /// @notice Empty URI supplied.
    error EmptyURI();

    /// @notice URI exceeds the configured byte length.
    error URITooLong(uint256 length, uint256 maximum);

    /// @notice Token id has no stored URI.
    error UnknownToken(uint256 tokenId);

    /// @notice Batch input arrays have different lengths.
    error BatchLengthMismatch(uint256 idsLength, uint256 urisLength);

    /// @notice Batch input exceeds MAX_BATCH_SIZE.
    error BatchTooLarge(uint256 length, uint256 maximum);

    /// @notice Restricts a function to the current owner.
    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner(msg.sender);
        _;
    }

    /// @notice Deploys the store with an initial owner.
    /// @param initialOwner Address that can write metadata.
    constructor(address initialOwner) {
        if (initialOwner == address(0)) revert ZeroAddress();
        owner = initialOwner;
        emit OwnershipTransferred(address(0), initialOwner);
    }

    /// @notice Transfers ownership to a new address.
    /// @param newOwner Address that will own the store.
    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert ZeroAddress();
        address previous = owner;
        owner = newOwner;
        emit OwnershipTransferred(previous, newOwner);
    }

    /// @notice Leaves the store without an owner.
    /// @dev Writes are disabled after renouncing ownership.
    function renounceOwnership() external onlyOwner {
        address previous = owner;
        owner = address(0);
        emit OwnershipTransferred(previous, address(0));
    }

    /// @inheritdoc ITokenMetadata
    function setURI(uint256 tokenId, string calldata uri) external override onlyOwner {
        _setURI(tokenId, uri);
    }

    /// @notice Writes URIs for multiple token ids in one transaction.
    /// @param tokenIds Token ids to update.
    /// @param uris URIs to store at the same positions.
    function setURIBatch(uint256[] calldata tokenIds, string[] calldata uris) external onlyOwner {
        uint256 length = tokenIds.length;
        if (length != uris.length) revert BatchLengthMismatch(length, uris.length);
        if (length > MAX_BATCH_SIZE) revert BatchTooLarge(length, MAX_BATCH_SIZE);
        for (uint256 i = 0; i < length; i++) {
            _setURI(tokenIds[i], uris[i]);
        }
    }

    /// @notice Removes the URI for a token id.
    /// @param tokenId Token id to clear.
    function clearURI(uint256 tokenId) external onlyOwner {
        if (!_hasRecord[tokenId]) revert UnknownToken(tokenId);
        delete _records[tokenId];
        _hasRecord[tokenId] = false;
        _removeKnownId(tokenId);
        emit URICleared(tokenId, msg.sender);
    }

    /// @inheritdoc ITokenMetadata
    function tokenURI(uint256 tokenId) external view override returns (string memory) {
        if (!_hasRecord[tokenId]) revert UnknownToken(tokenId);
        return _records[tokenId].uri;
    }

    /// @inheritdoc ITokenMetadata
    function hasURI(uint256 tokenId) external view override returns (bool) {
        return _hasRecord[tokenId];
    }

    /// @notice Returns the URI and metadata for a token id.
    function metadata(uint256 tokenId)
        external
        view
        returns (string memory uri, uint64 version, uint64 updatedAt)
    {
        if (!_hasRecord[tokenId]) revert UnknownToken(tokenId);
        MetadataRecord storage record = _records[tokenId];
        return (record.uri, record.version, record.updatedAt);
    }

    /// @notice Returns the current version for a token id.
    function uriVersion(uint256 tokenId) external view returns (uint64) {
        if (!_hasRecord[tokenId]) revert UnknownToken(tokenId);
        return _records[tokenId].version;
    }

    /// @notice Returns the last update timestamp for a token id.
    function updatedAt(uint256 tokenId) external view returns (uint64) {
        if (!_hasRecord[tokenId]) revert UnknownToken(tokenId);
        return _records[tokenId].updatedAt;
    }

    /// @notice Returns all token ids that currently have a URI.
    function knownTokenIds() external view returns (uint256[] memory) {
        return _knownIds;
    }

    /// @notice Returns the number of token ids that currently have a URI.
    function knownTokenCount() external view returns (uint256) {
        return _knownIds.length;
    }

    /// @notice Returns URIs for multiple token ids in one call.
    function tokenURIBatch(uint256[] calldata tokenIds) external view returns (string[] memory uris) {
        uint256 length = tokenIds.length;
        if (length > MAX_BATCH_SIZE) revert BatchTooLarge(length, MAX_BATCH_SIZE);
        uris = new string[](length);
        for (uint256 i = 0; i < length; i++) {
            uint256 tokenId = tokenIds[i];
            if (!_hasRecord[tokenId]) revert UnknownToken(tokenId);
            uris[i] = _records[tokenId].uri;
        }
    }

    function _setURI(uint256 tokenId, string memory uri) private {
        uint256 length = bytes(uri).length;
        if (length == 0) revert EmptyURI();
        if (length > MAX_URI_LENGTH) revert URITooLong(length, MAX_URI_LENGTH);
        MetadataRecord storage record = _records[tokenId];
        if (!_hasRecord[tokenId]) {
            _hasRecord[tokenId] = true;
            _knownIdIndex[tokenId] = _knownIds.length;
            _knownIds.push(tokenId);
        }
        record.uri = uri;
        record.updatedAt = uint64(block.timestamp);
        record.version += 1;
        emit URIUpdated(tokenId, uri, record.version, msg.sender);
    }

    function _removeKnownId(uint256 tokenId) private {
        uint256 index = _knownIdIndex[tokenId];
        uint256 lastIndex = _knownIds.length - 1;
        if (index != lastIndex) {
            uint256 lastId = _knownIds[lastIndex];
            _knownIds[index] = lastId;
            _knownIdIndex[lastId] = index;
        }
        _knownIds.pop();
        delete _knownIdIndex[tokenId];
    }
}
