"""Chuyển BaoCao_DoAn_SuperCalendar.docx sang LaTeX (XeLaTeX) trong thư mục BaoCao_LaTeX/.

Chạy: python docx2latex.py   → BaoCao_LaTeX/main.tex, BaoCao_LaTeX/images/*, BaoCao_LaTeX.zip
"""
import os, re, shutil, zipfile
import docx
from docx.oxml.ns import qn

BASE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(BASE, "BaoCao_DoAn_SuperCalendar.docx")
OUT = os.path.join(BASE, "BaoCao_LaTeX")
TEXT_CM = 16.0  # A4, lề trái 3 cm, phải 2 cm
EMU_CM = 360000

d = docx.Document(SRC)
body = list(d.element.body.iterchildren())
shutil.rmtree(os.path.join(OUT, "images"), ignore_errors=True)
os.makedirs(os.path.join(OUT, "images"), exist_ok=True)

# ---------- helpers ----------
SPECIAL = {"\\": r"\textbackslash{}", "&": r"\&", "%": r"\%", "$": r"\$", "#": r"\#", "_": r"\_\allowbreak{}", "/": r"/\allowbreak{}",
           "{": r"\{", "}": r"\}", "~": r"\textasciitilde{}", "^": r"\textasciicircum{}",
           "≤": r"$\le$", "≥": r"$\ge$", "→": r"$\rightarrow$", "←": r"$\leftarrow$", "↔": r"$\leftrightarrow$",
           "×": r"$\times$", "\u00a0": "~", "\t": " "}


def esc(t):
    return "".join(SPECIAL.get(ch, ch) for ch in t)


_img_n = [0]
_img_cache = {}


def save_image(blip):
    rid = blip.get(qn("r:embed"))
    if rid in _img_cache: return _img_cache[rid]
    part = d.part.related_parts[rid]
    ext = os.path.splitext(part.partname)[1]
    _img_n[0] += 1
    name = f"images/hinh{_img_n[0]:02d}{ext}"
    with open(os.path.join(OUT, name), "wb") as f: f.write(part.blob)
    _img_cache[rid] = name
    return name


def drawings(el):
    """[(path, width_cm)] of every picture inside el."""
    out = []
    for dr in el.iter(qn("w:drawing")):
        blip = next(dr.iter(qn("a:blip")), None)
        ext = next(dr.iter(qn("wp:extent")), None)
        if blip is None: continue
        w = int(ext.get("cx")) / EMU_CM if ext is not None else TEXT_CM
        out.append((save_image(blip), w))
    return out


def run_fmt(r):
    rp = r.find(qn("w:rPr"))
    get = lambda tag: rp.find(qn(tag)) if rp is not None else None
    on = lambda e: e is not None and e.get(qn("w:val")) not in ("0", "false")
    f = get("w:rFonts")
    mono = f is not None and f.get(qn("w:ascii")) == "Consolas"
    return on(get("w:b")), on(get("w:i")), mono


def runs_latex(el):
    """Inline text of a paragraph (hyperlink runs included), merged by formatting."""
    segs = []
    for r in el.iter(qn("w:r")):
        if r.find(qn("w:drawing")) is not None: continue
        t = "".join((x.text or "") if x.tag == qn("w:t") else ("\n" if x.tag == qn("w:br") else " ")
                    for x in r if x.tag in (qn("w:t"), qn("w:br"), qn("w:tab")))
        if not t: continue
        fmt = run_fmt(r)
        if segs and segs[-1][1] == fmt: segs[-1][0] += t
        else: segs.append([t, fmt])
    out = []
    for t, (b, i, mono) in segs:
        # URLs go to \url{} raw; everything else is escaped
        parts = re.split(r"(https?://[^\s,;)]+)", t)
        s = "".join(r"\url{" + x + "}" if k % 2 else esc(x) for k, x in enumerate(parts)).replace("\n", r"\newline ")
        if mono and s.strip() and len(parts) == 1: s = r"\code{" + s.replace(".", r".\allowbreak{}") + "}"
        if i and s.strip(): s = r"\textit{" + s + "}"
        if b and s.strip(): s = r"\textbf{" + s + "}"
        out.append(s)
    return "".join(out).strip()


def plain(el):
    return "".join(t.text or "" for t in el.iter(qn("w:t"))).strip()


def style(el):
    ps = el.find(qn("w:pPr"))
    st = ps.find(qn("w:pStyle")) if ps is not None else None
    sid = st.get(qn("w:val")) if st is not None else "Normal"
    return d.styles.get_by_id(sid, 1).name if sid else "Normal"


def align(el):
    jc = el.find(qn("w:pPr") + "/" + qn("w:jc"))
    return jc.get(qn("w:val")) if jc is not None else None


def is_list(el):
    return el.find(qn("w:pPr") + "/" + qn("w:numPr")) is not None


def all_bold(el):
    rs = [r for r in el.iter(qn("w:r")) if "".join(t.text or "" for t in r.iter(qn("w:t"))).strip()]
    return bool(rs) and all(run_fmt(r)[0] for r in rs)


# ---------- tables ----------
def tbl_rows(tbl):
    return [[c for c in tr.findall(qn("w:tc"))] for tr in tbl.findall(qn("w:tr"))]


def cell_text(tc):
    paras = [runs_latex(p) for p in tc.findall(qn("w:p"))]
    return r"\newline ".join(p for p in paras if p)


def table_block(tbl, caption):
    rows = tbl_rows(tbl)
    grid = [int(g.get(qn("w:w"))) for g in tbl.find(qn("w:tblGrid")).findall(qn("w:gridCol"))]
    tot = sum(grid)
    # total column width = \linewidth minus 2\tabcolsep per column
    cols = "".join(r">{\raggedright\arraybackslash}p{\dimexpr %.3f\linewidth-2\tabcolsep\relax}" % (g / tot) for g in grid)
    lines = [r"{\small", r"\begin{longtable}{|" + "|".join(">" + c for c in cols.split(">")[1:]) + "|}", r"\hline"]

    def row(cells, head=False):
        out = []
        for tc in cells:
            span = tc.find(qn("w:tcPr") + "/" + qn("w:gridSpan"))
            t = cell_text(tc)
            if head: t = r"\textbf{" + t + "}" if t and not t.startswith(r"\textbf") else t
            if span is not None:
                n = int(span.get(qn("w:val")))
                w = sum(grid[len(out):len(out) + n]) / tot
                t = r"\multicolumn{%d}{|p{\dimexpr %.3f\linewidth-2\tabcolsep\relax}|}{%s}" % (n, w, t)
            out.append(t)
        return " & ".join(out) + r" \\ \hline"

    head = row(rows[0], True)
    lines += [r"\rowcolor{headblue} " + head, r"\endfirsthead",
              r"\hline", r"\rowcolor{headblue} " + head, r"\endhead"]
    lines += [row(r) for r in rows[1:]]
    if caption: lines.append(r"\caption{%s}\\" % caption)
    lines += [r"\end{longtable}", "}"]
    return "\n".join(lines)


def code_block(tbl, caption):
    tc = tbl.find(".//" + qn("w:tc"))
    text = "\n".join("".join((x.text or "") if x.tag == qn("w:t") else ("\n" if x.tag == qn("w:br") else "\t")
                             for r in p.iter(qn("w:r")) for x in r if x.tag in (qn("w:t"), qn("w:br"), qn("w:tab")))
                     for p in tc.findall(qn("w:p")))
    out = [r"\begin{figure}[H]", r"\begin{Verbatim}[frame=single,fontsize=\footnotesize,breaklines,breakanywhere,tabsize=2,rulecolor=\color{gray},fillcolor=\color{codebg}]",
           text.rstrip(), r"\end{Verbatim}"]
    if caption: out.append(r"\caption{%s}" % caption)
    out.append(r"\end{figure}")
    return "\n".join(out)


def image_grid(tbl, caption):
    rows = tbl_rows(tbl)
    ncol = max(len(r) for r in rows)
    cols = []
    for j in range(ncol):
        imgs, labels = [], []
        for r in rows:
            if j < len(r):
                imgs += drawings(r[j])
                t = cell_text(r[j])
                if t: labels.append(t)
        cols.append((imgs, labels))
    w = 0.96 / ncol
    out = [r"\begin{figure}[H]", r"\centering"]
    for k, (imgs, labels) in enumerate(cols):
        out.append(r"\begin{minipage}[t]{%.3f\linewidth}\centering" % w)
        for path, wcm in imgs:
            out.append(r"\includegraphics[width=%.2f\linewidth,height=0.42\textheight,keepaspectratio]{%s}" % (min(wcm / (TEXT_CM * w), 1.0), path))
        caps = [CAP.sub("", t) for t in labels if CAP.match(t)]
        labels = [t for t in labels if not CAP.match(t)]
        if labels: out.append(r"\\[2pt]{\small " + r" ".join(labels) + "}")
        # "Hình 2.1: ..." written inside the table cell: number it like any other figure
        for c in caps: out.append(r"\captionof{figure}{%s}" % c)
        out.append(r"\end{minipage}" + (r"\hfill" if k < ncol - 1 else ""))
    if caption: out.append(r"\caption{%s}" % caption)
    out.append(r"\end{figure}")
    return "\n".join(out)


def figure(imgs, caption):
    out = [r"\begin{figure}[H]", r"\centering"]
    for path, wcm in imgs:
        out.append(r"\includegraphics[width=%.2f\linewidth,height=0.6\textheight,keepaspectratio]{%s}" % (min(wcm / TEXT_CM, 1.0), path))
    if caption: out.append(r"\caption{%s}" % caption)
    out.append(r"\end{figure}")
    return "\n".join(out)


# ---------- walk the body ----------
CAP = re.compile(r"^(Hình|Bảng)\s+\d+\.\d+:\s*")
blocks = []          # list of [kind, payload]; captions attach to the previous float
start = next(i for i, el in enumerate(body) if el.tag == qn("w:p") and plain(el) == "THÔNG TIN NHÓM VÀ ĐỀ TÀI")

# cover: logo is the only picture before `start`
logo = next((p for el in body[:start] for p, _ in drawings(el)), None)

in_list = False
for el in body[start:]:
    if el.tag == qn("w:tbl"):
        rows = tbl_rows(el)
        has_img = el.find(".//" + qn("a:blip")) is not None
        kind = "grid" if has_img else ("code" if len(rows) == 1 and len(rows[0]) == 1 else "table")
        blocks.append([kind, el, None]); continue
    if el.tag != qn("w:p"): continue
    st, txt = style(el), plain(el)
    if st.startswith("toc"): continue
    if st in ("HinhCaption", "BangCaption"):
        cap = CAP.sub("", runs_latex(el))
        if blocks and blocks[-1][0] in ("grid", "code", "table", "figure") and blocks[-1][2] is None:
            blocks[-1][2] = cap
        continue
    imgs = drawings(el)
    if imgs:
        blocks.append(["figure", imgs, None]); continue
    if not txt:
        continue
    if st == "Heading 1":
        blocks.append(["h1", txt, None]); continue
    if st == "Heading 2":
        blocks.append(["h2", re.sub(r"^\d+\.\d+\.\s*", "", txt), None]); continue
    if txt == "MỤC LỤC":
        blocks.append(["toc", None, None]); continue
    if is_list(el):
        blocks.append(["li", runs_latex(el), None]); continue
    if align(el) == "center" and all_bold(el) or (all_bold(el) and len(txt) < 80 and not txt.endswith(".")):
        blocks.append(["sub" if align(el) != "center" else "front", txt, None]); continue
    blocks.append(["p", runs_latex(el), None])

# ---------- emit ----------
L = []
prev = None
for kind, x, cap in blocks:
    if prev == "li" and kind != "li": L.append(r"\end{itemize}")
    if kind == "li" and prev != "li": L.append(r"\begin{itemize}")
    if kind == "li": L.append(r"\item " + x)
    elif kind == "p": L.append(x + "\n")
    elif kind == "sub": L.append(r"\subsection*{%s}" % esc(x))
    elif kind == "front":
        L.append(r"\chapter*{%s}" % esc(x)); L.append(r"\addcontentsline{toc}{chapter}{%s}" % esc(x))
    elif kind == "toc": L.append(r"\tableofcontents")
    elif kind == "h1":
        m = re.match(r"CHƯƠNG\s+\d+\.\s*(.*)", x)
        if m:
            L.append(r"\chapter{%s}" % esc(m.group(1)))
        elif x == "DANH MỤC BẢNG": L.append(r"\listoftables")
        elif x == "DANH MỤC HÌNH": L.append(r"\listoffigures")
        else:
            L.append(r"\chapter*{%s}" % esc(x)); L.append(r"\addcontentsline{toc}{chapter}{%s}" % esc(x))
    elif kind == "h2": L.append(r"\section{%s}" % esc(x))
    elif kind == "figure": L.append(figure(x, cap))
    elif kind == "grid": L.append(image_grid(x, cap))
    elif kind == "code": L.append(code_block(x, cap))
    elif kind == "table": L.append(table_block(x, cap))
    prev = kind
if prev == "li": L.append(r"\end{itemize}")
content = "\n".join(L)

cover_lines = [plain(el) for el in body[:start] if plain(el)]
cover_raw = [t.text for el in body[:start] for t in el.iter(qn("w:t"))]
members = re.findall(r"(\d{12})_([^\d]+?)(?=\d{12}_|GVHD|Thành phố|$)", "".join(cover_raw))
seen, mem = set(), []
for m in members:
    if m not in seen: seen.add(m); mem.append(m)
gvhd = re.search(r"GVHD:\s*([^N]+?)(?=Nhóm)", "".join(cover_raw)).group(1).strip()
place = re.search(r"(Thành phố Hồ Chí Minh, ngày [^T]+?năm \d{4})", "".join(cover_raw)).group(1)
title = "SuperCalendar – Ứng dụng di động quản lý lịch trình, công việc và ghi chú cá nhân"

preamble = r"""% !TEX program = xelatex
% Báo cáo đồ án SuperCalendar – chuyển từ BaoCao_DoAn_SuperCalendar.docx
% Biên dịch bằng XeLaTeX (Overleaf: Menu → Compiler → XeLaTeX).
\documentclass[a4paper,oneside]{report}
\usepackage[fontsize=13pt]{scrextend}  % cỡ chữ 13 pt theo mẫu
\usepackage{anyfontsize}
\usepackage[top=2cm,bottom=2cm,left=3cm,right=2cm]{geometry}
\usepackage{fontspec}
\setmainfont{TeX Gyre Termes}   % tương đương Times New Roman, đủ dấu tiếng Việt
\setmonofont{DejaVu Sans Mono}[Scale=0.85]
\usepackage{polyglossia}
\setdefaultlanguage{vietnamese}
\usepackage{setspace}\setstretch{1.3}
\setlength{\parskip}{6pt}\setlength{\parindent}{0pt}
\usepackage{graphicx,float,longtable,array,enumitem}
\usepackage[table]{xcolor}
\usepackage{fancyvrb,fvextra}
\usepackage{caption}
\usepackage{titlesec}
\usepackage{tocloft}
\usepackage{fancyhdr}
\usepackage[hidelinks]{hyperref}
\usepackage{xurl}

\definecolor{headblue}{HTML}{D9E2F3}
\definecolor{codebg}{HTML}{F2F2F2}
\definecolor{inlinebg}{HTML}{EFEFEF}
\definecolor{accent}{HTML}{1F4E79}
\newcommand{\code}[1]{{\ttfamily\small #1}}  % ngắt dòng được sau / _ .
\renewcommand{\arraystretch}{1.25}
\sloppy

% Chương / mục theo mẫu: "CHƯƠNG 1. TÊN CHƯƠNG", "1.1. Tên mục"
\titleformat{\chapter}[block]{\centering\bfseries\fontsize{14}{17}\selectfont}{CHƯƠNG \thechapter.}{0.4em}{\MakeUppercase}
\titleformat{name=\chapter,numberless}[block]{\centering\bfseries\fontsize{14}{17}\selectfont}{}{0pt}{\MakeUppercase}
\titlespacing*{\chapter}{0pt}{0pt}{18pt}
\titleformat{\section}{\bfseries\fontsize{13}{15}\selectfont}{\thesection.}{0.4em}{}
\titlespacing*{\section}{0pt}{12pt}{6pt}
\titleformat{\subsection}{\bfseries\fontsize{13}{15}\selectfont}{\thesubsection.}{0.4em}{}
\setcounter{secnumdepth}{1}
\setcounter{tocdepth}{1}

% Bảng x.y / Hình x.y, chú thích nghiêng, căn giữa, dưới bảng/hình
\captionsetup{labelsep=colon,font={it,small},justification=centering,skip=6pt}
\captionsetup[longtable]{position=below}
\renewcommand{\thefigure}{\thechapter.\arabic{figure}}  % phần trước Chương 1 ra 0.y
\renewcommand{\thetable}{\thechapter.\arabic{table}}
\urlstyle{same}
\renewcommand{\figurename}{Hình}
\renewcommand{\tablename}{Bảng}
\renewcommand{\contentsname}{MỤC LỤC}
\renewcommand{\listfigurename}{DANH MỤC HÌNH}
\renewcommand{\listtablename}{DANH MỤC BẢNG}
\renewcommand{\cftfigpresnum}{Hình~}\renewcommand{\cfttabpresnum}{Bảng~}
\setlength{\cftfignumwidth}{5em}\setlength{\cfttabnumwidth}{5em}
\renewcommand{\cftchappresnum}{CHƯƠNG }\setlength{\cftchapnumwidth}{6.5em}
\setlist{itemsep=2pt,topsep=2pt}

\pagestyle{fancy}\fancyhf{}\renewcommand{\headrulewidth}{0pt}
\fancyfoot[C]{Trang \thepage}
\fancypagestyle{plain}{\fancyhf{}\fancyfoot[C]{Trang \thepage}}

\begin{document}
"""

cover = r"""\begin{titlepage}
\begin{center}
\fboxsep=0pt
\framebox[\linewidth]{\begin{minipage}[t][0.93\textheight][t]{0.94\linewidth}
\centering\vspace{1cm}
{\large\bfseries %s\\[2pt] %s\par}
\vspace{1cm}
%s
\vspace{1cm}
{\Large\bfseries BÁO CÁO ĐỒ ÁN\par}\vspace{4pt}
{\large\bfseries CHUYÊN NGÀNH: CÔNG NGHỆ THÔNG TIN\par}
\vspace{1.2cm}
{\large\bfseries TÊN ĐỀ TÀI\par}\vspace{6pt}
{\fontsize{19}{24}\selectfont\bfseries\color{accent} %s\par}
\vfill
\begin{flushright}\begin{minipage}{0.62\linewidth}\large
\textbf{GVHD:} %s\\[4pt]
\textbf{Nhóm 20 – SVTH:}\\
%s
\end{minipage}\end{flushright}
\vfill
{\large\itshape %s\par}
\vspace{1cm}
\end{minipage}}
\end{center}
\end{titlepage}
\setcounter{page}{1}
""" % (esc(cover_lines[0]), esc(cover_lines[1]),
       (r"\includegraphics[width=4cm]{%s}\par" % logo) if logo else "",
       esc(title), esc(gvhd), r"\\".join(esc(f"{m}_{n.strip()}") for m, n in mem), esc(place))

with open(os.path.join(OUT, "main.tex"), "w", encoding="utf-8") as f:
    f.write(preamble + cover + content + "\n\\end{document}\n")

zp = os.path.join(BASE, "BaoCao_LaTeX.zip")
with zipfile.ZipFile(zp, "w", zipfile.ZIP_DEFLATED) as z:
    for root, _, files in os.walk(OUT):
        for fn in files:
            full = os.path.join(root, fn)
            z.write(full, os.path.relpath(full, OUT))
print("blocks", len(blocks), "images", _img_n[0], "members", mem, "gvhd", gvhd)
