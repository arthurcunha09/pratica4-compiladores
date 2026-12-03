principal:
;     a = 1
    LD R1, #1
;     b = 1
    LD R2, #1
;     c = 1
    LD R3, #1
;     d = 10
    LD R4, #10
;     t1 = a + b
    ADD R5, R1, R2
;     t2 = t1 * c
    MUL R5, R5, R3
;     t3 = t2 - d
    SUB R5, R5, R4
;     resultado = t3
    ST a, R1
    ST b, R2
    ST c, R3
    ST d, R4
    ST resultado, R5
    HALT
