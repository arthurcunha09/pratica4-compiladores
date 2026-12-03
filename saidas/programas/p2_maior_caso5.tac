
principal:
    a = 30
    b = 2
    c = 30
    ifFalse a >= b goto L1
    ifFalse a >= c goto L2
    maior = a
    goto L3
L2:
    maior = c
L3:
    goto L4
L1:
    ifFalse b >= c goto L5
    maior = b
    goto L6
L5:
    maior = c
L6:
L4:
