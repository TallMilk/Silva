"""Run with python -m unittest test_pdf after installing requirements.txt."""
import subprocess
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

import pdfplumber
from pypdf import PdfReader, PdfWriter
from pypdf.generic import DecodedStreamObject, NameObject

SCRIPT = Path(__file__).with_name("silva_pdf.py").resolve()


def fixture(path):
    writer = PdfWriter()
    for content in [
        b"0.15 g 0 0 330 480 re f",       # available paper on the right
        b"0.15 g 150 0 330 480 re f",     # same amount, opposite side
        b"0.15 g 0 0 480 480 re f",       # no paper at all
        b"",                              # blank page
        b"0.15 g 0 0 330 480 re f",       # rotated page
    ]:
        page = writer.add_blank_page(width=480, height=480)
        stream = DecodedStreamObject()
        stream.set_data(content)
        page[NameObject("/Contents")] = writer._add_object(stream)
    writer.pages[-1].rotate(90)
    writer.write(path)


class FinishedPDF(unittest.TestCase):
    def test_document_first(self):
        with TemporaryDirectory() as folder:
            source = Path(folder) / "source document.pdf"
            dest = Path(folder) / "decorated copy.pdf"
            fixture(source)
            original = source.read_bytes()
            command = [sys.executable, str(SCRIPT), str(source), str(dest),
                       "--dpi", "72", "--trees", "1", "--step", "0"]
            subprocess.run(command, check=True, cwd=folder)
            self.assertEqual(source.read_bytes(), original)
            data = dest.read_bytes()
            self.assertNotEqual(subprocess.run(command, capture_output=True).returncode, 0)
            self.assertEqual(dest.read_bytes(), data)
            before, after = PdfReader(source), PdfReader(dest)
            self.assertEqual(len(after.pages), 5)
            for n, (a, b) in enumerate(zip(before.pages, after.pages)):
                self.assertEqual(a.mediabox, b.mediabox)
                self.assertEqual(a.rotation, b.rotation)
                old = a.get_contents().get_data()
                if n < 2:
                    self.assertEqual(b["/Contents"][-1].get_object().get_data(), old)
                    self.assertIn(b"/Artifact BMC", b.get_contents().get_data())
                    im = b.images[0].image.convert("RGB")
                    left, right = im.crop((0,0,342,480)), im.crop((138,0,480,480))
                    protected, open_area = (left,right) if n == 0 else (right,left)
                    self.assertEqual(protected.getextrema(), ((255,255),)*3)
                    self.assertLess(open_area.getextrema()[0][0], 170)
                else:
                    self.assertEqual(b.get_contents().get_data(), old)
                    self.assertEqual(len(b.images), 0)
            with pdfplumber.open(dest) as pdf:
                self.assertEqual([len(p.images) for p in pdf.pages],[1,1,0,0,0])


if __name__ == "__main__":
    unittest.main()
