import numpy as np

lines = []
with open("mat.txt") as f:
    lines = f.readlines()

mat = list(map(lambda x: list(map(lambda y: int(y), x.split())), lines[:-1]))
m = len(mat[0])
print(m)
while len(mat) < m:
    mat.append(list([0]*m))
# (int(x[1:-2].split(',')[0]), int(x[1:-2].split(',')[1]))
# int(x[1:-1].split(',')[0]),int(x[1:-1].split(',')[1])
result = list(map(lambda x: [int(x[1:-1].split(',')[0]),int(x[1:-1].split(',')[1])], lines[-1].split(' ')))
while len(result) < m:
    result.append([0, 0])
print(mat[0][:5])
print("result", result[:5])

a = np.array(mat)
print(a.shape)
b = np.array(result)
print(b.shape)
print(np.allclose(a @ result, b))
x, residuals, rank, s = np.linalg.lstsq(a, b)
np.round(x)

print(x[34])
print(np.round(x[34]).astype(int))

print(x[539])
print(np.round(x[539]).astype(int))