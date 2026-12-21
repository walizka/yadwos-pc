import socket, sys, time
K = {' ':'spc','-':'minus','=':'equal','/':'slash','.':'dot',',':'comma',';':'semicolon',"'":'apostrophe',
     '\n':'ret','\\':'backslash','[':'bracket_left',']':'bracket_right','`':'grave_accent'}
S = {'+':'equal','@':'2','_':'minus','>':'dot','<':'comma',':':'semicolon','"':'apostrophe','|':'backslash',
     '!':'1','#':'3','$':'4','%':'5','^':'6','&':'7','*':'8','(':'9',')':'0','{':'bracket_left','}':'bracket_right','~':'grave_accent','?':'slash'}
s = socket.socket(socket.AF_UNIX); s.connect(sys.argv[1])
for ch in sys.argv[2]:
    if ch.isupper(): k = 'shift-' + ch.lower()
    elif ch in S: k = 'shift-' + S[ch]
    else: k = K.get(ch, ch)
    s.send(f"sendkey {k}\n".encode()); time.sleep(0.03)
time.sleep(0.5)
