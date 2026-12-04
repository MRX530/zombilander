extends RefCounted
## Binary Variant data preserves Vector2/Vector2i and dictionary keys.
## Never decode objects. Digest detects corruption, not malicious tampering.
const MAGIC: int = 0x5a4f4d42
const VERSION: int = 1
const MAX_BYTES: int = 64*1024*1024
const HEADER: int = 44

static func digest(data: PackedByteArray) -> PackedByteArray:
	var context = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(data)
	return context.finish()

static func encode(payload: Dictionary) -> PackedByteArray:
	var data: PackedByteArray = var_to_bytes(payload)
	if data.is_empty() or data.size()>MAX_BYTES: return PackedByteArray()
	var result = PackedByteArray()
	result.resize(12)
	result.encode_u32(0,MAGIC)
	result.encode_u32(4,VERSION)
	result.encode_u32(8,data.size())
	result.append_array(digest(data))
	result.append_array(data)
	return result

static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.size()<HEADER or bytes.size()>MAX_BYTES+HEADER: return {}
	if bytes.decode_u32(0)!=MAGIC or bytes.decode_u32(4)!=VERSION: return {}
	var size: int = bytes.decode_u32(8)
	if size!=bytes.size()-HEADER: return {}
	var data: PackedByteArray = bytes.slice(HEADER)
	if digest(data)!=bytes.slice(12,HEADER): return {}
	var decoded = bytes_to_var(data)
	if not decoded is Dictionary: return {}
	return decoded
