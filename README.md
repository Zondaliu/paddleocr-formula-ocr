# Local formula OCR with PaddleOCR-VL

Turn a folder of equation crops into an editable Markdown notebook. Each entry pairs the original PNG with its recognized LaTeX so you can check the transcription while reading. I built this workflow to convert **688 equation images** for my image-processing course notes.

**[View four example inputs and their actual model outputs](examples/results.md)**

## Run a sample, then the batch

Use Windows PowerShell 5.1 or PowerShell 7. Start the local server in LM Studio and load the vision model `paddleocr-vl-1.6`. The client defaults to `http://localhost:1234`. For another compatible vision server, pass its base URL with `-ServerBaseUrl` and its served model ID with `-Model`.

```powershell
.\run_formula_ocr.ps1 -CheckOnly  # Count the example PNGs without sending requests
.\run_formula_ocr.ps1 -Limit 2    # Recognize the first two pending images
.\run_formula_ocr.ps1             # Finish the same folder
```

Open `examples/ocr-results.md` in a Markdown viewer with math support. For your own images, pass `-ImageDirectory 'C:\my-equations'`. The script reads PNG files directly inside that folder and saves the report and checkpoint beside them.

## How it works

The script sends one image at a time with the prompt `Formula Recognition:` to the local chat completions endpoint. After each response, it saves the raw model text in a JSON checkpoint and writes a Markdown report with display-math delimiters. Subsequent runs skip successful files with matching names and SHA-256 hashes for the same endpoint and model. A failed image gets one more attempt per run, up to three attempts by default. Use `-RetryFailed` to try it again, or `-ReprocessAll` to start a fresh run.

## Results and review

The original LM Studio run finished with **688 completed, 0 failed**. All 688 current input files match their recorded hashes. This measures batch completion. Formula accuracy across the full set has not been scored against reference transcriptions.

The four examples use independently rendered inputs. Their saved outputs were produced with the same PaddleOCR-VL 1.6 GGUF model and vision projector through a local llama.cpp server. Running two images, resuming, and running again processed **2, 2, and 0** images respectively.

For review, compare subscripts and exponents first, then fraction grouping, integral bounds, and matrix rows and columns. The matrix example preserves all four entries but bolds the variable *A*. In the course batch, one German label, *vektorielles Bild*, came back as individually spaced letters. Both issues appeared in responses marked successful.
