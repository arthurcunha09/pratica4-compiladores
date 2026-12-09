principal:
;     t1 = - 4
    LD R1, #4
    MUL R1, R1, #-1
;     a = t1
;     b = 4
    LD R2, #4
;     c = 9
    LD R3, #9
;     d = 0
    LD R4, #0
;     t2 = a + b
    ADD R5, R1, R2
;     t3 = t2 * c
    MUL R5, R5, R3
;     t4 = t3 - d
    SUB R5, R5, R4
;     resultado = t4
    ST a, R1
    ST b, R2
    ST c, R3
    ST d, R4
    ST resultado, R5
    HALT
