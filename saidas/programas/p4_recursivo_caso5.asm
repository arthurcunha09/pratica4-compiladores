principal:
;     param 12
;     t4 = call calcularFatorial, 1
    LD R1, #12
    PUSH R1
    POP R1
    CALL calcularFatorial
;     resultado = t4
    ST resultado, R0
    HALT

calcularFatorial:
;     ifFalse n <= 1 goto L1
    ST calcularFatorial_n, R1
    SUB R2, R1, #1
    BGTZ R2, L1
;     return 1
    LD R0, #1
    RET
L1:
;     t1 = n - 1
    LD R1, calcularFatorial_n
    SUB R2, R1, #1
;     param t1
;     t2 = call calcularFatorial, 1
    PUSH R1
    PUSH R2
    POP R1
    CALL calcularFatorial
    POP R1
;     t3 = n * t2
    MUL R1, R1, R0
;     return t3
    MOV R0, R1
    RET
