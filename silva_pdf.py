"""Grow Silva artwork in a finished PDF. No editing of the input file."""
import argparse
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

import pdfplumber
from PIL import Image
from pypdf import PdfReader, PdfWriter
from pypdf.generic import (
    ArrayObject, ByteStringObject, DecodedStreamObject, DictionaryObject,
    NameObject as Name, NumberObject as Number,
)

HERE = Path(__file__).resolve().parent


def measure(page, pad):
    """Combine measured geometry and rendered marks, including outlined text."""
    boxes = []
    scale = 1000 / page.height

    def reserve(x0, top, x1, bottom, extra=0):
        margin = (pad + extra) * scale
        boxes.append((x0 * scale - margin, top * scale - margin,
                      (x1 - x0) * scale + 2 * margin, (bottom - top) * scale + 2 * margin))

    for obj in page.chars + page.images + page.annots + page.lines + page.rects:
        reserve(obj["x0"], obj["top"], obj["x1"], obj["bottom"],
                float(obj.get("linewidth") or 0) / 2)
    # Use runs of marked pixels to catch paths, custom fonts and nested
    # graphics missed by extraction. Keep whitespace within hollow paths.
    picture = page.to_image(height=500, antialias=True).original.convert("L")
    sx, sy = page.width / picture.width, page.height / picture.height
    pixels = picture.load()
    marked = False
    for y in range(picture.height):
        start = None
        for x in range(picture.width + 1):
            if x < picture.width and pixels[x, y] < 253:
                marked = True
                if start is None:
                    start = x
            elif start is not None:
                reserve(start * sx, y * sy, x * sx, (y + 1) * sy)
                start = None
    return boxes if marked else []


def underlay(writer, page, png):
    """Prepend a self-contained artifact and leave the original streams intact."""
    with Image.open(png) as im:
        if im.mode != "P":
            raise ValueError("Expected Silva's indexed PNG")
        palette = bytes(im.getpalette())
        img = DecodedStreamObject()
        img.set_data(im.tobytes())
        img.update({
            Name("/Type"): Name("/XObject"), Name("/Subtype"): Name("/Image"),
            Name("/Width"): Number(im.width), Name("/Height"): Number(im.height),
            Name("/BitsPerComponent"): Number(8),
            Name("/ColorSpace"): ArrayObject([Name("/Indexed"), Name("/DeviceRGB"),
                Number(len(palette) // 3 - 1), ByteStringObject(palette)]),
        })
    # Detach shared resource dictionaries before extending the current page.
    resources = DictionaryObject(page["/Resources"]) if "/Resources" in page else DictionaryObject()
    objects = DictionaryObject(resources["/XObject"]) if "/XObject" in resources else DictionaryObject()
    key = Name("/Silva")
    while key in objects:
        key = Name(str(key) + "A")
    objects[key] = writer._add_object(img.flate_encode())
    resources[Name("/XObject")] = objects
    page[Name("/Resources")] = resources
    width, height = float(page.mediabox.width), float(page.mediabox.height)
    stream = DecodedStreamObject()
    stream.set_data((f"/Artifact BMC\nq\n{width:.6f} 0 0 {height:.6f} 0 0 cm\n"
                     f"{key} Do\nQ\nEMC\n").encode("ascii"))
    original = page.raw_get("/Contents") if "/Contents" in page else ArrayObject()
    old = original.get_object()
    items = list(old) if isinstance(old, ArrayObject) else [original]
    page[Name("/Contents")] = ArrayObject([writer._add_object(stream), *items])


def paint(args):
    if args.output.exists():
        raise ValueError("Choose a new output path. Existing files are preserved.")
    reader = PdfReader(args.input)
    if reader.is_encrypted:
        raise ValueError("Use an unencrypted input PDF.")
    if "/Perms" in reader.root_object or any(
        f.get("/FT") == "/Sig" for f in (reader.get_fields() or {}).values()
    ):
        raise ValueError("Decorate the document before signing it.")
    writer = PdfWriter(clone_from=reader)
    # Finish parsing the entire input before invoking the first brush.
    pages = []
    with pdfplumber.open(args.input) as doc:
        for page, target in zip(doc.pages, writer.pages):
            box = target.mediabox
            if (target.rotation or list(box) != list(target.cropbox) or box.left or box.bottom
                    or target.user_unit != 1 or page.width / page.height > 2):
                print(f"Page {page.page_number} kept unchanged (unsupported page geometry)")
                continue
            boxes = measure(page, args.clearance)
            if boxes:
                pages.append((page.page_number, page.width, page.height, boxes))
            page.close()
    with TemporaryDirectory() as folder:
        for index, (num, width, height, boxes) in enumerate(pages, 1):
            plan = Path(folder) / f"{index}.txt"
            pixels = min(3600, round(height * args.dpi / 72))
            seed = args.seed + (num - 1) * args.step
            with plan.open("w", encoding="ascii") as f:
                print(width * 1000 / height, pixels, seed, args.trees, args.water, args.strength, file=f)
                print(args.species, args.palette, sep="\n", file=f)
                for rect in boxes:
                    print(*rect, file=f)
        if pages:
            subprocess.run(["texlua", "paint-page.lua", folder, str(len(pages)), args.layout], cwd=HERE, check=True)
        for index, (num, _, _, _) in enumerate(pages, 1):
            png = Path(folder) / f"{index}.png"
            if png.exists():
                underlay(writer, writer.pages[num - 1], png)
        with args.output.open("xb") as out:
            writer.write(out)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("input", type=Path)
    cli.add_argument("output", type=Path)
    cli.add_argument("--layout", choices=["auto", "forest", "adaptive"], default="auto")
    cli.add_argument("--trees", type=int, choices=range(1, 7), default=3)
    cli.add_argument("--species", choices=["mixed","oak","cherry","birch","willow","spruce"], default="mixed")
    cli.add_argument("--palette", choices=["glade","rain","honey"], default="glade")
    cli.add_argument("--seed", type=int, default=17)
    cli.add_argument("--step", type=int, default=1)
    cli.add_argument("--clearance", type=float, default=12)
    cli.add_argument("--dpi", type=int, default=144)
    cli.add_argument("--water", type=float, default=.68)
    cli.add_argument("--strength", type=float, default=1)
    args = cli.parse_args()
    if not (0 <= args.water <= 1 and 0 < args.strength <= 1 and 72 <= args.dpi <= 300
            and 0 <= args.clearance <= 1000 and 0 <= args.seed < 2147483647 and 0 <= args.step <= 1000000):
        cli.error("Invalid render settings. See README.md for supported ranges.")
    try:
        paint(args)
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        cli.error(str(error))


if __name__ == "__main__":
    main()
