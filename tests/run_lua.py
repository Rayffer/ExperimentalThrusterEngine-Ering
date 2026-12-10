# Local test runner for systems with liblua5.4 but no lua executable.
import ctypes as C,sys,os
lib=C.CDLL('liblua5.4.so.0');lib.luaL_newstate.restype=C.c_void_p
lib.luaL_openlibs.argtypes=[C.c_void_p];lib.luaL_loadfilex.argtypes=[C.c_void_p,C.c_char_p,C.c_char_p];lib.luaL_loadfilex.restype=C.c_int
lib.lua_pcallk.argtypes=[C.c_void_p,C.c_int,C.c_int,C.c_int,C.c_longlong,C.c_void_p];lib.lua_pcallk.restype=C.c_int
lib.lua_tolstring.argtypes=[C.c_void_p,C.c_int,C.c_void_p];lib.lua_tolstring.restype=C.c_char_p;lib.lua_close.argtypes=[C.c_void_p]
s=lib.luaL_newstate();lib.luaL_openlibs(s)
r=lib.luaL_loadfilex(s,os.fsencode(sys.argv[1]),None)
if not r:r=lib.lua_pcallk(s,0,0,0,0,None)
if r: raise RuntimeError(lib.lua_tolstring(s,-1,None).decode())
lib.lua_close(s)
