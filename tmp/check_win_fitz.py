import sys
print(sys.executable)
try:
    import fitz
    print("fitz-ok", getattr(fitz, "__doc__", "")[:40])
except Exception as e:
    print("fitz-fail", type(e).__name__, e)
