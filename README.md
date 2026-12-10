# Boxed formulas from PDF to LaTeX

My lecturer boxed the key formulas in our image-processing slides. I wanted to extract all of those formulas, turn them into editable LaTeX, and collect them in a separate set of revision notes.

The Python script finds and crops the formula boxes in the PDF. The PowerShell script sends those crops to a local PaddleOCR-VL server and writes a Markdown report with each image next to its LaTeX.

I ran both steps locally, so the lecture material stayed on my computer. I left the original 688 crops out of the repository because the lecture slides are copyrighted. See the [sample PDF](examples/boxed-formulas.pdf) and [example transcriptions](examples/results.md).

## Extract formulas from a PDF

Run the following from the repository root in PowerShell with Python 3.11 or later.

```powershell
python -m pip install -r requirements.txt
python .\extract_boxed_formulas.py .\examples\boxed-formulas.pdf --output .\formula-crops
```

The sample produces two PNGs. For a batch, list the PDFs before `--output` and choose a new output directory. In `boxed-formulas_p0001_b02.png`, `p0001` is the PDF page and `b02` is the second detected box on that page, numbered from top to bottom and then left to right.

Running the extractor with its default settings on the 12 lecture PDFs reproduced all 688 crops used for OCR, with matching box coordinates, filenames, and image dimensions.

The detector reads filled rectangles and paths with `pdfplumber`. By default it keeps the slides’ pale yellow (`#FFFFCC`), filters by box size and by the presence of at least three characters in common math fonts, then crops the rendered page with PDFium and Pillow. It discards crops with too few dark pixels. Use `--color FFFF99` for a different RGB fill or `--min-math-chars 0` for boxes whose contents are embedded as images or use a different font. The PDF needs to contain the colored boxes as vector shapes.

## Transcribe the crops locally

Use Windows PowerShell 5.1 or PowerShell 7. Start the local server in LM Studio and load `paddleocr-vl-1.6`. The client defaults to `http://localhost:1234`. For another compatible vision server, pass its base URL with `-ServerBaseUrl` and its served model ID with `-Model`.

```powershell
.\run_formula_ocr.ps1 -ImageDirectory .\formula-crops
```

Open `formula-crops/ocr-results.md` to check the crops and copy the LaTeX into your notes. Pass `-Limit 2` to check the first two results before processing the rest of a batch. For PNGs you already have, point `-ImageDirectory` at their folder or omit it to use the four files in `examples/`. Add `-CheckOnly` to count the PNGs without calling the server.

## Resuming a batch

The script sends one image at a time with the prompt `Formula Recognition:`. I set `temperature` to `0` to reduce sampling variation when transcribing the same equation twice.

After each attempt, the script updates `.formula_ocr_state.json` and `ocr-results.md`. Run the same command after an interruption. With the same server and model, completed files are skipped if their names and SHA-256 hashes still match.

A failed image gets one attempt per run, up to three attempts in total. Use `-RetryFailed` for another attempt after that, or `-ReprocessAll` to start over.

## Results and review

The LM Studio run returned LaTeX for all 688 images. To estimate accuracy, I drew a random sample of 30 (Python `random.seed(2026)`) and compared each image with its rendered LaTeX. The verdict for every sample is in [review.csv](review.csv).

| Verdict | Count |
| --- | --- |
| Correct | 18 |
| Formatting only (bold or italic changed, missing space; same meaning) | 4 |
| Content error (wrong symbol, wrong structure, wrong text) | 8 |

So 22 of 30 (73%) were usable without edits to the maths. The 8 errors cluster in a few places:

- **German text inside formulas** (2): a note cut off with its letters spaced apart, and *Länge* read as *Längle*. The full set has more, e.g. *vektorielles Bild* came back with spaces between individual letters.
- **The lecture's 2D convolution operator** `**` (2): read as `\ast` with an extra symbol, or as `\**`, which renders as a single star.
- **Look-alike symbols and structure** (3): a bold vector **o** read as 0, a complement bar placed over the wrong part, and a subscript turned into a matrix row with an unbalanced brace, so that output does not compile.
- **Slide annotations** (1): the model invented a term where the slide had an arrow pointing at the equation.

For my notes this meant: trust the plain equations, but check every formula that contains German words, `**` or overbars.

The four examples use separately rendered PNGs and the same PaddleOCR-VL 1.6 GGUF model and vision projector, served locally with llama.cpp. In the matrix example, the model transcribed all four entries correctly but changed the italic *A* to bold.
