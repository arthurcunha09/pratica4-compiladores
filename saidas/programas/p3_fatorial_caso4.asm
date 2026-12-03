principal:
;     n = 12
    LD R1, #12
;     i = 2
    LD R2, #2
;     resultado = 1
    LD R3, #1
    ST n, R1
    ST i, R2
    ST resultado, R3
L1:
;     ifFalse i <= n goto L2
    LD R1, i
    LD R2, n
    SUB R3, R1, R2
    BGTZ R3, L2
;     t1 = resultado * i
    LD R1, resultado
    LD R2, i
    MUL R1, R1, R2
;     resultado = t1
;     t2 = i + 1
    ADD R2, R2, #1
;     i = t2
;     goto L1
    ST i, R2
    ST resultado, R1
    BR L1
L2:
    HALT
