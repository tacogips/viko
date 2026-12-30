"""Compare the production sampler with independent Python math and powers."""
import math
import subprocess
import sys

if len(sys.argv) != 2:
    raise SystemExit("usage: check_taylor_numeric.py SAMPLER")
rows = subprocess.check_output([sys.argv[1]], text=True).splitlines()
if len(rows) != 24:
    raise SystemExit(f"Expected 24 Taylor samples, got {len(rows)}")
for row in rows:
    x, degree, sine, term, polynomial, error = row.split()
    x, degree = float(x), int(degree)
    sine, term, polynomial, error = map(float, (sine, term, polynomial, error))
    terms = [(-1)**n * x**(2*n+1) / math.factorial(2*n+1)
             for n in range((degree+1)//2)]
    expected = (math.sin(x), terms[-1], sum(terms), math.sin(x)-sum(terms))
    for name, got, want in zip(("sine", "term", "polynomial", "error"),
                               (sine, term, polynomial, error), expected):
        if not math.isfinite(got) or abs(got-want) > 1e-12:
            raise SystemExit(f"{name} mismatch at {x}, degree {degree}: {got} != {want}")
print("Verified 24 Taylor samples against Python sin and signed terms")
