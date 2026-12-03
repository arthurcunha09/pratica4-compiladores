principal:
;     t1 = - 8
    LD R1, #8
    MUL R1, R1, #-1
;     a = t1
;     t2 = - 3
    LD R2, #3
    MUL R2, R2, #-1
;     b = t2
;     t3 = - 1
    LD R3, #1
    MUL R3, R3, #-1
;     c = t3
;     ifFalse a >= b goto L1
    ST a, R1
    ST b, R2
    ST c, R3
    SUB R4, R1, R2
    BLTZ R4, L1
;     ifFalse a >= c goto L2
    LD R1, a
    LD R2, c
    SUB R3, R1, R2
    BLTZ R3, L2
;     maior = a
    LD R1, a
;     goto L3
    ST maior, R1
    BR L3
L2:
;     maior = c
    LD R1, c
    ST maior, R1
L3:
;     goto L4
    BR L4
L1:
;     ifFalse b >= c goto L5
    LD R1, b
    LD R2, c
    SUB R3, R1, R2
    BLTZ R3, L5
;     maior = b
    LD R1, b
;     goto L6
    ST maior, R1
    BR L6
L5:
;     maior = c
    LD R1, c
    ST maior, R1
L6:
L4:
    HALT
