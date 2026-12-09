
principal:
    n = 12
    i = 2
    resultado = 1
L1:
    ifFalse i <= n goto L2
    t1 = resultado * i
    resultado = t1
    t2 = i + 1
    i = t2
    goto L1
L2:
