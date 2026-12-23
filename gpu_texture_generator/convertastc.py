import os
import subprocess
import argparse
import shutil
import tempfile
from PIL import Image
import sys
import numpy as np

Image.MAX_IMAGE_PIXELS = None

# Smallest files first
BLOCK_SIZES = ["10x10", "8x8", "6x6", "5x5"]
# Images with up to this many pixels use 4x4, as they stay small
SMALL_IMAGE = 512 * 512
# Highest errors allowed, from 0 to 255: overall, then in gradients, where blocks and bands show first.
# Backgrounds fill the screen and are few, so they are held to more than animation sheets
BACKGROUND_LIMITS = (4.0, 0.5)
SHEET_LIMITS = (11.0, 1.4)
# A smaller block has to lower the error by this much to be worth its size
MIN_GAIN = 0.25

def get_astcenc_path():
    script_dir = os.path.dirname(os.path.abspath(__file__))
    exe_name = "astcenc.exe" if os.name == "nt" else "astcenc"
    astcenc_path = os.path.join(script_dir, exe_name)
    if not os.path.isfile(astcenc_path):
        print(f"Error: '{exe_name}' not found. Please install it from https://github.com/ARM-software/astc-encoder/releases")
        sys.exit(1)
    return astcenc_path

def parse_args():
    parser = argparse.ArgumentParser(description="Compress images in a folder using astcenc.")
    parser.add_argument('-i', '--input', required=True, help="Input folder containing PNG images.")
    parser.add_argument('-o', '--output', required=True, help="Output folder for ASTC compressed images.")
    return parser.parse_args()

def tile_errors(original, decoded):
    """How far each 16x16 tile is from the original, from 0 to 255, and whether the tile is smooth. Empty tiles are left out."""
    size = 16
    height, width = original.shape[:2]
    pad_width = -width % size
    errors, smooth = [], []

    # A strip at a time, as sheets can be too large to compare whole
    for y in range(0, height, size):
        strips = []
        for image in (original, decoded):
            strip = image[y:y + size].astype(np.float32)
            strip = np.pad(strip, ((0, size - strip.shape[0]), (0, pad_width), (0, 0)))
            strips.append(strip.reshape(size, -1, size, 4).transpose(1, 0, 2, 3).reshape(-1, size * size, 4))

        used = strips[0][..., 3].max(1) > 0
        before, after = strips[0][used], strips[1][used]
        errors.append(np.sqrt(((before - after) ** 2).mean((1, 2))))
        smooth.append(before.std(1).max(1) < 12)

    return np.concatenate(errors), np.concatenate(smooth)

def worst_errors(original, decoded):
    """The errors of the worst tiles, overall and in gradients. An average hides them behind the empty parts of a sheet."""
    errors, smooth = tile_errors(original, decoded)
    return [float(np.percentile(e, 99)) if len(e) else 0.0 for e in (errors, errors[smooth])]

def is_sheet(input_path):
    """Whether an atlas file comes with the image, next to it or in the images folder."""
    base = os.path.splitext(os.path.abspath(input_path))[0]
    bases = (base, base.replace("images-png", "images"))
    return any(os.path.isfile(b + ext) for b in bases for ext in (".xml", ".json", ".txt"))

def existing_block_size(path):
    if not os.path.isfile(path):
        return None
    with open(path, "rb") as file:
        header = file.read(6)
    return f"{header[4]}x{header[5]}"

def load_premultiplied(path):
    with Image.open(path) as img:
        arr = np.array(img.convert("RGBA"))
    for row in arr:
        row[:, :3] = np.round(row[:, :3] * (row[:, 3:] / 255.0))
    return arr

def compress(astcenc_tool, input_path, output_path, temp_folder):
    """Compress with the largest block that still looks right, and return it. A file already there is never made coarser."""
    original = load_premultiplied(input_path)
    existing = existing_block_size(output_path)
    if original.shape[0] * original.shape[1] <= SMALL_IMAGE or existing == "4x4":
        block_sizes = ["4x4"]
    else:
        block_sizes = BLOCK_SIZES[BLOCK_SIZES.index(existing) if existing in BLOCK_SIZES else 0:]
    limits = SHEET_LIMITS if is_sheet(input_path) else BACKGROUND_LIMITS
    compressed_path = os.path.join(temp_folder, "compressed.astc")
    best_path = os.path.join(temp_folder, "best.astc")
    decoded_path = os.path.join(temp_folder, "decoded.png")
    best, best_errors = None, None

    for block_size in block_sizes:
        subprocess.run([
            astcenc_tool,
            "-cl",
            input_path,
            compressed_path,
            block_size,
            "-verythorough",
            "-silent",
            "-pp-premultiply",
            "-perceptual"
        ], check=True)

        errors = None
        if len(block_sizes) > 1:
            subprocess.run([astcenc_tool, "-dl", compressed_path, decoded_path, "-silent"], check=True)
            with Image.open(decoded_path) as img:
                errors = worst_errors(original, np.array(img.convert("RGBA")))

        if best is None or any(old > limit and new < old * (1 - MIN_GAIN) for new, old, limit in zip(errors, best_errors, limits)):
            shutil.move(compressed_path, best_path)
            best, best_errors = block_size, errors
        if errors is None or all(error <= limit for error, limit in zip(best_errors, limits)):
            break

    shutil.move(best_path, output_path)
    return best

def main():
    args = parse_args()
    input_folder = args.input
    output_folder = args.output

    if not os.path.isdir(input_folder):
        print(f"The input folder '{input_folder}' does not exist.")
        return

    os.makedirs(output_folder, exist_ok=True)
    astcenc_tool = get_astcenc_path()
    temp_folder = tempfile.mkdtemp()

    for root, dirs, files in os.walk(input_folder):
        for file in files:
            if not file.lower().endswith(".png"):
                continue

            input_path = os.path.join(root, file)
            rel_path = os.path.relpath(root, input_folder)
            output_dir = os.path.join(output_folder, rel_path)
            os.makedirs(output_dir, exist_ok=True)
            output_path = os.path.join(output_dir, file.replace(".png", ".astc"))

            try:
                block_size = compress(astcenc_tool, input_path, output_path, temp_folder)
                print(f"Compressed {file} to {output_path} with block size {block_size}")
            except subprocess.CalledProcessError as e:
                print(f"Error running command: {e}")

    shutil.rmtree(temp_folder)
    print("Processing complete.")

if __name__ == "__main__":
    main()
