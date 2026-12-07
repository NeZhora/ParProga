import ctypes as ct
import os
from pathlib import Path
import sys


def compile_ptx(dll, source, tile_size):
    os.environ["PATH"] = str(dll.parent) + os.pathsep + os.environ.get("PATH", "")
    with os.add_dll_directory(str(dll.parent)):
        nvrtc = ct.CDLL(str(dll))
        program = ct.c_void_p()
        nvrtc.nvrtcCreateProgram.argtypes = (
            ct.POINTER(ct.c_void_p), ct.c_char_p, ct.c_char_p, ct.c_int,
            ct.POINTER(ct.c_char_p), ct.POINTER(ct.c_char_p),
        )
        nvrtc.nvrtcGetErrorString.restype = ct.c_char_p

        def check(status):
            if status:
                raise RuntimeError(nvrtc.nvrtcGetErrorString(status).decode())

        check(nvrtc.nvrtcCreateProgram(ct.byref(program), source.read_bytes(),
                                       source.name.encode(), 0, None, None))
        try:
            options = (ct.c_char_p * 2)(b"--gpu-architecture=compute_75",
                                      f"-DTILE_SIZE={tile_size}".encode())
            size = ct.c_size_t()
            status = nvrtc.nvrtcCompileProgram(program, len(options), options)
            if status:
                check(nvrtc.nvrtcGetProgramLogSize(program, ct.byref(size)))
                log = ct.create_string_buffer(size.value)
                check(nvrtc.nvrtcGetProgramLog(program, log))
                raise RuntimeError(log.value.decode(errors="replace"))

            check(nvrtc.nvrtcGetPTXSize(program, ct.byref(size)))
            ptx = ct.create_string_buffer(size.value)
            check(nvrtc.nvrtcGetPTX(program, ptx))
            return ptx.raw
        finally:
            nvrtc.nvrtcDestroyProgram(ct.byref(program))


if __name__ == "__main__":
    library, output = map(Path, sys.argv[1:])
    tile_size = 16
    try:
        ptx = compile_ptx(library.resolve(), Path(__file__).with_name("matmul_kernel.cu"), tile_size)
    except (OSError, RuntimeError) as error:
        sys.exit(f"CUDA kernel compilation failed: {error}")
    values = [", ".join(map(str, ptx[i:i + 16])) for i in range(0, len(ptx), 16)]
    output.write_text(f"#define CUDA_TILE_SIZE {tile_size}\n"
                      "static const char matmul_ptx[] = {\n    "
                      + ",\n    ".join(values) + "\n};\n", encoding="ascii")
