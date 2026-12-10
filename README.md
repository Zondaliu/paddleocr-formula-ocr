# Local formula OCR with PaddleOCR-VL

I used this PowerShell script to transcribe **688 equation images** for my image-processing course notes. It sends each PNG to a local PaddleOCR-VL server and writes a Markdown file with the image followed by its LaTeX.

I ran OCR locally so the lecture material stayed on my machine. I left the original 688 crops out of this repository because the lecture slides are copyrighted. The [four example images and their LaTeX transcriptions](examples/results.md) use equations rendered specifically for this project.

## Run a sample, then the batch

Use Windows PowerShell 5.1 or PowerShell 7. Start the local server in LM Studio and load the vision model `paddleocr-vl-1.6`. The client defaults to `http://localhost:1234`. For another compatible vision server, pass its base URL with `-ServerBaseUrl` and its served model ID with `-Model`.

```powershell
.\run_formula_ocr.ps1 -CheckOnly  # Count the example PNGs without sending requests
.\run_formula_ocr.ps1 -Limit 2    # Recognize the first two pending images
.\run_formula_ocr.ps1             # Finish the same folder
```

I start with `-Limit 2` so I can check the rendered fractions and subscripts in `examples/ocr-results.md` before processing the rest of the folder. For your own images, pass `-ImageDirectory 'C:\my-equations'`. The script reads PNG files directly inside that folder and saves the report and checkpoint beside them.

## Resuming a batch

The script sends one image at a time with the prompt `Formula Recognition:`. I set `temperature` to `0` to reduce sampling variation when transcribing the same equation twice.

After each attempt, the script updates `.formula_ocr_state.json` and `ocr-results.md`. Run the same command after an interruption. With the same server and model, completed files are skipped if their names and SHA-256 hashes still match.

A failed image gets one attempt per run, up to three attempts in total. Use `-RetryFailed` for another attempt after that, or `-ReprocessAll` to start over.

## Results and review

The LM Studio run returned LaTeX for all 688 images. I haven't measured transcription accuracy across the full set. One error I found while reviewing the notes was the German label *vektorielles Bild*, which came back with spaces between individual letters.

The four examples use separately rendered PNGs and the same PaddleOCR-VL 1.6 GGUF model and vision projector, served locally with llama.cpp. In the matrix example, the model transcribed all four entries correctly but changed the italic *A* to bold.
