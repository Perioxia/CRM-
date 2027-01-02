"""The PDFs draw with a built-in Helvetica: Western punctuation prints, other scripts cannot."""
from app.services.sales.quote_pdf import multi_page_pdf


def test_dashes_bullets_quotes_and_the_rupee_sign_survive():
    pdf = multi_page_pdf(["Plan — Monthly • “Pro” ₹500, café"])
    assert "Plan — Monthly • “Pro” Rs.500, café".encode("cp1252") in pdf
    assert b"/Encoding /WinAnsiEncoding" in pdf
