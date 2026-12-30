package crossbyte._internal.deflatex;

#if cpp
import haxe.io.Bytes;
import haxe.zip.Compress;

/**
	Shadows crossbyte's `NativeZlib`, which calls zlib by its classic names. Our hxcpp builds zlib-ng with `zng_`
	names, so those never link; `haxe.zip` goes through hxcpp's own glue instead.
**/
@:noCompletion
class NativeZlib
{
	public static inline var LEVEL:Int = 6;

	/** A zlib stream (RFC 1950): what HTTP calls `deflate`. **/
	public static function zlib(input:Bytes):Bytes
	{
		return Compress.run(input, LEVEL);
	}

	/** Raw DEFLATE (RFC 1951): the zlib stream less its 2-byte header and 4-byte Adler-32. **/
	public static function raw(input:Bytes):Bytes
	{
		final stream:Bytes = zlib(input);
		return stream.sub(2, stream.length - 6);
	}

	/** An unnamed gzip member (RFC 1952): a 10-byte header, the raw DEFLATE, then its CRC-32 and length. **/
	public static function gzip(input:Bytes):Bytes
	{
		final body:Bytes = raw(input);
		final out:Bytes = Bytes.alloc(body.length + 18);
		out.fill(0, 10, 0);
		out.set(0, 0x1f);
		out.set(1, 0x8b);
		out.set(2, 8);
		out.blit(10, body, 0, body.length);
		final crc:CRC32 = new CRC32();
		crc.updateBytes(input, 0, input.length);
		out.setInt32(body.length + 10, crc.value);
		out.setInt32(body.length + 14, input.length);
		return out;
	}
}
#end
