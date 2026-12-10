"""Crop the formulas my lecturer boxed in the slides for OCR and LaTeX study notes."""

import argparse
import re
from contextlib import closing
from pathlib import Path
from tempfile import TemporaryDirectory

import pdfplumber
import pypdfium2 as pdfium


MATH_FONTS = ("timesnewroman", "times-italic", "symbol", "math", "cmmi", "cmsy", "mt-extra")
RENDER_SCALE = 2.35
MARGIN = 5.5


def parse_color(value):
    value = value.removeprefix("#")
    if not re.fullmatch(r"[0-9a-fA-F]{6}", value):
        raise argparse.ArgumentTypeError("use a six-digit RGB color such as FFFFCC")
    return tuple(int(value[index:index + 2], 16) / 255 for index in (0, 2, 4))


def count_math_chars(chars, box):
    x0, top, x1, bottom = box
    return sum(
        x0 - 0.5 <= char["x0"] and char["x1"] <= x1 + 0.5
        and top - 0.5 <= char["top"] and char["bottom"] <= bottom + 0.5
        and any(font in char["fontname"].lower() for font in MATH_FONTS)
        for char in chars
    )


def formula_boxes(page, color, min_math_chars):
    candidates = []
    for obj in (*page.rects, *page.curves):
        fill = obj.get("non_stroking_color")
        if not obj.get("fill") or not isinstance(fill, (list, tuple)) or len(fill) != 3:
            continue
        if any(abs(actual - target) >= 1e-6 for actual, target in zip(fill, color)):
            continue
        width, height = obj["width"], obj["height"]
        if width < page.width * 0.12 or height < page.height * 0.025:
            continue
        if width > page.width * 0.98 and height > page.height * 0.85:
            continue
        candidates.append(tuple(round(obj[key], 2) for key in ("x0", "top", "x1", "bottom")))

    unique = []
    for box in sorted(candidates):
        if any(sum(abs(a - b) for a, b in zip(box, prior)) < 2 for prior in unique):
            continue
        unique.append(box)
    if min_math_chars:
        unique = [box for box in unique if count_math_chars(page.chars, box) >= min_math_chars]
    return sorted(unique, key=lambda box: (box[1], box[0]))


def crop_box(image, origin, box):
    x0, top, x1, bottom = box
    origin_x, origin_top = origin
    left = max(0, round((x0 - origin_x - MARGIN) * RENDER_SCALE))
    upper = max(0, round((top - origin_top - MARGIN) * RENDER_SCALE))
    right = min(image.width, round((x1 - origin_x + MARGIN) * RENDER_SCALE))
    lower = min(image.height, round((bottom - origin_top + MARGIN) * RENDER_SCALE))
    if left < right and upper < lower:
        return image.crop((left, upper, right, lower))
    return None


def extract_pdf(source, stem, output, color, min_math_chars):
    count = 0
    with pdfplumber.open(source) as objects, pdfium.PdfDocument(source) as rendering:
        for index, page in enumerate(objects.pages):
            boxes = formula_boxes(page, color, min_math_chars)
            if not boxes:
                page.close()
                continue

            # PDFium renders the visible page. Both boxes are in pdfplumber's top-left coordinates.
            origin = (
                max(page.mediabox[0], page.cropbox[0]),
                max(page.mediabox[1], page.cropbox[1]),
            )
            with closing(rendering[index]) as rendered_page:
                with closing(rendered_page.render(scale=RENDER_SCALE)) as bitmap:
                    image = bitmap.to_pil().convert("RGB")
            for number, box in enumerate(boxes, 1):
                crop = crop_box(image, origin, box)
                if crop is None or sum(crop.convert("L").histogram()[:120]) < 200:
                    continue
                name = f"{stem}_p{index + 1:04d}_b{number:02d}.png"
                crop.save(output / name, optimize=True)
                count += 1
            page.close()
    return count


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pdf", type=Path, nargs="+", help="one or more PDF files")
    parser.add_argument("--output", type=Path, required=True, help="directory to create for the PNG crops")
    parser.add_argument("--color", type=parse_color, default="FFFFCC", help="box fill in hex (default: FFFFCC)")
    parser.add_argument("--min-math-chars", type=int, default=3, help="minimum math-font characters (0 disables this filter)")
    args = parser.parse_args()
    if args.min_math_chars < 0:
        parser.error("--min-math-chars must be zero or greater")

    sources = {}
    for source in args.pdf:
        if source.suffix.lower() != ".pdf" or not source.is_file():
            parser.error(f"not a PDF file: {source}")
        stem = re.sub(r"[^\w-]+", "_", source.stem).strip("_") or "formula"
        if stem.casefold() in sources:
            parser.error(f"PDF filenames must produce distinct output prefixes: {source}")
        sources[stem.casefold()] = (stem, source)

    output = args.output.resolve()
    if output.exists():
        parser.error(f"choose a new output directory: {output} already exists")
    output.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix=".formula-crops-", dir=output.parent) as temp:
        staging = Path(temp) / "crops"
        staging.mkdir()
        total = 0
        for stem, source in sources.values():
            count = extract_pdf(source, stem, staging, args.color, args.min_math_chars)
            print(f"{source.name}: {count} crops", flush=True)
            total += count
        if not total:
            parser.exit(1, "No formula crops found. Check the fill color and math-font filter.\n")
        staging.rename(output)
    print(f"Saved {total} PNGs to {output}")


if __name__ == "__main__":
    main()
