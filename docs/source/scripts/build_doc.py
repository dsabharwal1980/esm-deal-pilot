import sys, subprocess
from docx import Document
from docx.oxml.ns import qn
from docx.oxml import OxmlElement
from docx.shared import Pt, RGBColor, Inches
md, out = sys.argv[1], sys.argv[2]
subprocess.run(['pandoc', md, '-o', out + '.docx', '--reference-doc=ref.docx', '--resource-path=.', '-f', 'markdown+raw_attribute'], check=True)
d = Document(out + '.docx')
def shade(cell, hexc):
    tcPr = cell._tc.get_or_add_tcPr(); sh = OxmlElement('w:shd'); sh.set(qn('w:val'), 'clear'); sh.set(qn('w:color'), 'auto'); sh.set(qn('w:fill'), hexc); tcPr.append(sh)
TOTAL = 6.9
for t in d.tables:
    b = OxmlElement('w:tblBorders')
    for e in ['top', 'left', 'bottom', 'right', 'insideH', 'insideV']:
        x = OxmlElement(f'w:{e}'); x.set(qn('w:val'), 'single'); x.set(qn('w:sz'), '4'); x.set(qn('w:color'), 'C9D3E0'); b.append(x)
    t._tbl.tblPr.append(b)
    n = len(t.columns)
    # column widths from the text length in each column (bounded), so long text columns get room
    lens = [0] * n; cnt = 0
    for row in list(t.rows)[1:] or list(t.rows):   # the typical text length in each column (a rare long cell does not widen it)
        cnt += 1
        for j, c in enumerate(row.cells[:n]): lens[j] += min(120, len(c.text))
    lens = [max(4, l / max(1, cnt)) for l in lens]
    tot = sum(lens) or 1
    ws = [max(0.9, TOTAL * l / tot) for l in lens]; k = TOTAL / sum(ws); ws = [w * k for w in ws]
    if n == 2 and t.rows[0].cells[0].text.startswith('Layer '): ws = [1.9, TOTAL - 1.9]   # the six layers: name in the first column
    t.autofit = False
    for gc, w in zip(t._tbl.tblGrid.findall(qn('w:gridCol')), ws): gc.set(qn('w:w'), str(int(w * 1440)))
    lay = OxmlElement('w:tblLayout'); lay.set(qn('w:type'), 'fixed'); t._tbl.tblPr.append(lay)
    for i, row in enumerate(t.rows):
        for j, c in enumerate(row.cells):
            if j < n: c.width = Inches(ws[j])
            for p in c.paragraphs:
                for r in p.runs: r.font.size = Pt(9)
            if i == 0:
                shade(c, '0C2340')
                for p in c.paragraphs:
                    for r in p.runs: r.font.color.rgb = RGBColor(255, 255, 255); r.font.bold = True
            elif i % 2 == 0: shade(c, 'F4F7FB')
for s in d.sections: s.left_margin = s.right_margin = Inches(0.75); s.top_margin = s.bottom_margin = Inches(0.75)
# pictures no wider than the text area
for shp in d.inline_shapes:
    if shp.width > Inches(TOTAL):
        ratio = Inches(TOTAL) / shp.width; shp.width = Inches(TOTAL); shp.height = int(shp.height * ratio)
d.save(out + '.docx')
subprocess.run(['soffice', '--headless', '--convert-to', 'pdf', out + '.docx', '--outdir', '.'], capture_output=True)
print('built', out)
