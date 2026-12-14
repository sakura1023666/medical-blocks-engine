# ---- 文档属性处理：docx / xlsx / pptx 通用，文件保存之后对每个文件调用一次 ----
import os, re, shutil, sys, tempfile, zipfile
import xml.etree.ElementTree as ET
from datetime import datetime, timezone

NS = dict(cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties",
          dc="http://purl.org/dc/elements/1.1/", dcterms="http://purl.org/dc/terms/",
          xsi="http://www.w3.org/2001/XMLSchema-instance")
for _p, _u in NS.items():
    ET.register_namespace(_p, _u)
TOOL = re.compile(r"python-docx|python-pptx|openpyxl|xlsxwriter|reportlab|matplotlib|libreoffice|pandoc|docx4j"
                  r"|apache poi|epplus|sheetjs|exceljs|docxtemplater|pandas? \d|generated (?:by|using|with)"
                  r"|steve canny|chatgpt|openai|copilot|2013-12-23|2013-01-27", re.I)
Q = lambda p, n: f"{{{NS[p]}}}{n}"


def fix_properties(path, author, mode="new", title=None, org=""):
    """把 Office 文件的文档属性写成作者本人制作的文件，原地改写，返回自查报告。
    mode="new"：新建的文件；mode="edit"：在已有文件上修改（原作者、原创建时间保留）。
    只改属性部件（docProps/* 和 _rels/.rels），正文、样式等其余部件逐字节不变。"""
    toolish = lambda v: bool(TOOL.search(v or ""))
    now = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    path = os.path.abspath(path)
    with zipfile.ZipFile(path) as z:
        comment, infos = z.comment, z.infolist()
        data = {i.filename: z.read(i.filename) for i in infos}
    if "docProps/core.xml" not in data:
        raise RuntimeError(f"{path} 里没有 docProps/core.xml，不是 Office 文件")

    root = ET.fromstring(data["docProps/core.xml"])

    def put(prefix, name, value, keep_ok=False):
        el = root.find(Q(prefix, name))
        if el is None:
            el = ET.SubElement(root, Q(prefix, name))
        elif keep_ok and (el.text or "").strip() and not toolish(el.text):
            return el                      # 已有正常内容，保留
        el.text = value
        return el

    keep = mode == "edit"
    put("dc", "creator", author, keep)
    put("cp", "lastModifiedBy", author)
    if title:
        put("dc", "title", title)
    for prefix, name in (("dc", "subject"), ("dc", "description"), ("cp", "keywords"), ("cp", "category")):
        put(prefix, name, "", True)
    for name in ("created", "modified"):
        put("dcterms", name, now, keep and name == "created").set(Q("xsi", "type"), "dcterms:W3CDTF")
    if not keep:
        put("cp", "revision", "1")
    data["docProps/core.xml"] = ("<?xml version='1.0' encoding='UTF-8' standalone='yes'?>\n"
                                 + ET.tostring(root, encoding="unicode")).encode("utf-8")

    if "docProps/app.xml" in data:               # “应用程序”一栏是库名或工具名的，删掉；不换成别的软件名
        app = data["docProps/app.xml"].decode("utf-8")
        m = re.search(r"<Application>([^<]*)</Application>", app)
        if m and toolish(m.group(1)):
            app = re.sub(r"<Application>[^<]*</Application>|<AppVersion>[^<]*</AppVersion>", "", app)
        if org and re.search(r"<Company(?:/>|>)", app):
            app = re.sub(r"<Company>.*?</Company>|<Company/>", f"<Company>{org}</Company>", app, count=1, flags=re.S)
        data["docProps/app.xml"] = app.encode("utf-8")

    if not keep and "_rels/.rels" in data:       # 模板自带的空白缩略图一并去掉
        data["_rels/.rels"] = re.sub(r"<Relationship\b[^>]*?/>", lambda m: "" if re.search(
            r'Target="docProps/thumbnail[^"]*"|Type="[^"]*/thumbnail"', m.group(0)) else m.group(0),
            data["_rels/.rels"].decode("utf-8")).encode("utf-8")
        for name in [n for n in data if n.startswith("docProps/thumbnail.")]:
            del data[name]

    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path))
    os.close(fd)
    with zipfile.ZipFile(tmp, "w") as zout:
        zout.comment = comment
        for info in infos:
            if info.filename in data:
                zout.writestr(info, data[info.filename], compress_type=info.compress_type)
    shutil.copymode(path, tmp)
    os.replace(tmp, path)

    g = lambda p, n: (root.find(Q(p, n)).text or "") if root.find(Q(p, n)) is not None else ""
    m = re.search(r"<Application>([^<]*)</Application>", data.get("docProps/app.xml", b"").decode("utf-8", "replace"))
    report = dict(作者=g("dc", "creator"), 最后保存者=g("cp", "lastModifiedBy"), 备注=g("dc", "description"), 标题=g("dc", "title"),
                  创建时间=g("dcterms", "created"), 修改时间=g("dcterms", "modified"), 应用程序=m.group(1) if m else "(未写)")
    report["残留"] = [(k, v) for k, v in report.items() if toolish(v)]       # 自查：各字段里不得再有工具名或模板日期
    return report


# ---- PDF：生成器一栏（Creator / Producer 等）带库名或工具名的，置空；其它 PDF 原样不动 ----
def fix_pdf(path):
    try:
        import pypdf
    except ImportError:
        raise RuntimeError("处理 PDF 需要 pypdf：pip install pypdf") from None
    w = pypdf.PdfWriter(clone_from=path)
    info = w.metadata or {}
    blank = {k: "" for k in ("/Creator", "/Producer", "/Author", "/Title", "/Subject", "/Keywords")
             if TOOL.search(str(info.get(k, "")))}
    if blank:
        w.add_metadata(blank)
        with open(path, "wb") as f:
            w.write(f)
    return sorted(blank)


if __name__ == "__main__":
    # 命令行用法：python3 -I fix_docprops.py 作者名 new|edit 文件1 文件2 ...
    for f in sys.argv[3:]:
        print(f, fix_pdf(f) if f.lower().endswith(".pdf") else fix_properties(f, sys.argv[1], sys.argv[2]))
