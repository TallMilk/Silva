"""Regression test for the Silva example PDFs. Requires pypdf and pdfplumber."""
import sys
from pathlib import Path
import pdfplumber
from pypdf import PdfReader

def check(art,plain,expected):
    a,b=PdfReader(art),PdfReader(plain)
    assert len(a.pages)==len(b.pages)==len(expected)
    with pdfplumber.open(art) as pa,pdfplumber.open(plain) as pb:
        for n,(p,q,x,y,decor) in enumerate(zip(a.pages,b.pages,pa.pages,pb.pages,expected),1):
            text=p.extract_text()
            assert text==q.extract_text() and text.strip()
            assert x.extract_text()==y.extract_text()
            assert "\ufffd" not in text
            def letters(page):
                return [(ch["text"],ch["x0"],ch["top"],ch["x1"],ch["bottom"]) for ch in page.chars]
            assert letters(x)==letters(y)
            fonts=p["/Resources"]["/Font"]
            for f in fonts.values():
                font=f.get_object()
                assert "/ToUnicode" in font
                face=font["/DescendantFonts"][0].get_object() if "/DescendantFonts" in font else font
                descriptor=face["/FontDescriptor"]
                assert any(k in descriptor for k in ["/FontFile","/FontFile2","/FontFile3"])
            stream=p.get_contents().get_data()
            assert len(x.images)==int(decor)
            if decor:
                start=stream.index(b"/Artifact BMC")
                end=stream.index(b"EMC",start)
                assert b" Do" in stream[start:end] and b"BT" not in stream[start:end]
                # Inspect the actual image colors in an expanded box around every word.
                im=x.images[0]
                rgb=p.images[0].image.convert("RGB")
                sx,sy=rgb.width/im["width"],rgb.height/im["height"]
                for word in x.extract_words():
                    u=max(0,int((word["x0"]-im["x0"]-6)*sx))
                    v=max(0,int((word["top"]-im["top"]-6)*sy))
                    r=min(rgb.width,int((word["x1"]-im["x0"]+6)*sx))
                    d=min(rgb.height,int((word["bottom"]-im["top"]+6)*sy))
                    if u<r and v<d:
                        assert rgb.crop((u,v,r,d)).getextrema()==((255,255),)*3,word
            print(f"{art} page {n} | {len(x.chars)} glyphs | {len(x.images)} images | passed")
    if art=="resume.pdf":
        text=a.pages[0].extract_text()
        last=-1
        for term in ["Mara Ellis","Forest Ecologist","mara@example.org","(503) 555-0142",
                     "Summary","Experience","Senior Forest Ecologist","2022","Present",
                     "Restoration Technician","Education","Technical Skills","Python"]:
            last=text.index(term,last+1)
        assert "68%" in text and "87%" in text and text.count("•")==5

if __name__=="__main__":
    check("resume.pdf","plain.pdf",[True])
    if "--finished" in sys.argv:
        check("finished.pdf","plain.pdf",[True])
        a,b = PdfReader("finished.pdf"), PdfReader("plain.pdf")
        assert a.pages[0]["/Contents"][-1].get_object().get_data()==b.pages[0].get_contents().get_data()
    if "--proof" in sys.argv:
        check("proof.pdf","baseline.pdf",[True,True,False])
        check("field.pdf","field-plain.pdf",[True,True,True])
