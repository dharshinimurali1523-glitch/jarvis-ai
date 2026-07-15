"""
File AI helpers (Section 5): extracts text from uploaded documents so it can
be handed to the LLM for summarization, translation, grammar correction, etc.
"""
import io

from pypdf import PdfReader

MAX_EXTRACTED_CHARS = 60_000  # keep well under typical context limits


def extract_text(filename: str, contents: bytes) -> str:
    lower = filename.lower()

    if lower.endswith(".pdf"):
        text = _extract_pdf_text(contents)
    elif lower.endswith((".txt", ".md", ".csv")):
        text = contents.decode("utf-8", errors="ignore")
    else:
        raise ValueError(
            "Unsupported file type. Supported: .pdf, .txt, .md, .csv "
            "(add python-docx for Word support)."
        )

    return text[:MAX_EXTRACTED_CHARS]


def _extract_pdf_text(contents: bytes) -> str:
    reader = PdfReader(io.BytesIO(contents))
    pages_text = []
    for page in reader.pages:
        pages_text.append(page.extract_text() or "")
    return "\n\n".join(pages_text)
