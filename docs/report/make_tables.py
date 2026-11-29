"""Builds LaTeX table bodies from docs/test_results.csv (the real output of sql/05_tests.sql).
Usage: python3 make_tables.py   ->  tests_main.tex, tests_all.tex"""
import csv, os

HERE = os.path.dirname(os.path.abspath(__file__))
CSV_PATH = os.path.join(HERE, "..", "test_results.csv")

def esc(s):
    out = []
    for ch in s:
        out.append({"&": r"\&", "%": r"\%", "$": r"\$", "#": r"\#", "_": r"\_", "{": r"\{",
                    "}": r"\}", ">": r"\textgreater{}", "<": r"\textless{}", "~": r"\textasciitilde{}",
                    "^": r"\textasciicircum{}", "\\": r"\textbackslash{}"}.get(ch, ch))
    return "".join(out)

rows = list(csv.DictReader(open(CSV_PATH, newline="")))
assert len(rows) == 21, f"expected 21 tests, found {len(rows)}"

def body(selected):
    lines = []
    for r in rows:
        if selected is not None and int(r["test_id"]) not in selected:
            continue
        status = r["status"]
        lines.append(" & ".join([r["test_id"], esc(r["category"]), esc(r["test_name"]),
                                 esc(r["expected"]), esc(r["actual"]), status]))
    # Rows are joined with \\ but the file does NOT end with one: the including .tex file adds the final \\
    # (a trailing \\ at the end of an \input'd file breaks the following \bottomrule).
    return " \\\\\n".join(lines) + "\n"

MAIN_IDS = {2, 4, 6, 7, 8, 10, 11, 12, 15, 16}
open(os.path.join(HERE, "tests_main.tex"), "w").write(body(MAIN_IDS))
open(os.path.join(HERE, "tests_all.tex"), "w").write(body(None))

passed = sum(r["status"] == "Pass" for r in rows)
normal = sum(r["category"] == "Normal" for r in rows)
print(f"{len(rows)} tests: {normal} normal, {len(rows) - normal} invalid; {passed} passed")
