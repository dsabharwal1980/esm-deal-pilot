cd /workspace/Atlas/guide; pandoc -o ref.docx --print-default-data-file reference.docx; python3 - <<'EOF'
from docx import Document
from docx.shared import Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
d=Document('ref.docx')
NAVY=RGBColor(0x0C,0x23,0x40); BLUE=RGBColor(0x0B,0x5C,0xAB); INK=RGBColor(0x10,0x20,0x33)
for name,size,col in [('Title',30,NAVY),('Subtitle',15,BLUE),('Heading 1',20,NAVY),('Heading 2',14,BLUE),('Heading 3',12,INK)]:
    try:
        s=d.styles[name]; s.font.size=Pt(size); s.font.color.rgb=col; s.font.name='Calibri'; s.font.bold = name!='Subtitle'
    except KeyError: pass
for name in ['Normal','Body Text','First Paragraph','Compact']:
    try: s=d.styles[name]; s.font.name='Calibri'; s.font.size=Pt(10.5); s.font.color.rgb=INK
    except KeyError: pass
d.save('ref.docx')
EOF
