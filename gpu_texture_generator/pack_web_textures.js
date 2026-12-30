// Compresses the ASTC and BC textures of the web build with Zstandard. project.hxp runs it with emsdk's Node.
// Usage: node pack_web_textures.js list.json, a list of { source, output, atlas }

const fs = require ("fs");
const path = require ("path");
const zlib = require ("zlib");

const LEVEL = 12;
const JOBS = 8;

// WebGPU only takes whole blocks. Frames are found by their pixels, so an atlas can grow to them.
function growToBlocks (file, bytes)
{
	if (file.endsWith (".astc"))
	{
		for (const axis of [0, 1])
		{
			const block = bytes[4 + axis];
			const position = 7 + axis * 3;
			bytes.writeUIntLE (Math.ceil (bytes.readUIntLE (position, 3) / block) * block, position, 3);
		}
	}
	else
	{
		for (const position of [12, 16])
		{
			bytes.writeUInt32LE (Math.ceil (bytes.readUInt32LE (position) / 4) * 4, position);
		}
	}
}

async function pack ({ source, output, atlas })
{
	const bytes = await fs.promises.readFile (source);
	if (atlas) growToBlocks (source, bytes);

	const packed = await new Promise ((resolve, reject) =>
		zlib.zstdCompress (bytes, { params: { [zlib.constants.ZSTD_c_compressionLevel]: LEVEL } }, (error, result) => error ? reject (error) : resolve (result)));

	await fs.promises.mkdir (path.dirname (output), { recursive: true });
	await fs.promises.writeFile (output, packed);
}

async function main ()
{
	const list = JSON.parse (fs.readFileSync (process.argv[2], "utf8"));
	const next = async () => { while (list.length) await pack (list.pop ()); };
	await Promise.all (Array.from ({ length: JOBS }, next));
}

main ().catch ((error) => { console.error (error); process.exit (1); });
