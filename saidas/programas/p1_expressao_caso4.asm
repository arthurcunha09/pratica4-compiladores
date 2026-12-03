principal:
;     a = 1073741822
    LD R1, #1073741822
;     b = 1
    LD R2, #1
;     c = 2
    LD R3, #2
;     t1 = - 1
    LD R4, #1
    MUL R4, R4, #-1
;     d = t1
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
