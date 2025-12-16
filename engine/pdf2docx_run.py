# pdf2docx_run.py
# usage: python pdf2docx_run.py "input.pdf" "output.docx"
import sys
from pdf2docx import Converter

if len(sys.argv) < 3:
    print("Usage: pdf2docx_run.py <input.pdf> <output.docx>")
    sys.exit(2)

src = sys.argv[1]
dst = sys.argv[2]

cv = Converter(src)
cv.convert(dst)
cv.close()
print("PDF->DOCX done:", dst)
