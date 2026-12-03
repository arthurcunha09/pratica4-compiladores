
calcularFatorial:
    ifFalse n <= 1 goto L1
    return 1
L1:
    t1 = n - 1
    param t1
    t2 = call calcularFatorial, 1
    t3 = n * t2
    return t3

principal:
    param 12
    t4 = call calcularFatorial, 1
    resultado = t4
