#!/usr/bin/env python3
"""Baixa só os modelos de exportação necessários do pacote oficial do Godot.

O pacote .tpz oficial tem ~1,35 GB (todas as plataformas). Como ele é um zip,
lê só o índice e os arquivos pedidos via HTTP Range (~97 MB para o Windows).

Uso:
    fetch_export_templates.py 4.5.1 templates/windows_release_x86_64.exe ...
    fetch_export_templates.py 4.5.1 --list

Os arquivos vão para ~/.local/share/godot/export_templates/<versão>.stable/,
onde o Godot os procura. version.txt é sempre incluído.
"""

import io
import os
import ssl
import sys
import urllib.request
import zipfile


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    version = sys.argv[1]
    wanted = sys.argv[2:]
    url = ("https://github.com/godotengine/godot/releases/download/"
           f"{version}-stable/Godot_v{version}-stable_export_templates.tpz")
    cafile = os.environ.get("SSL_CERT_FILE")
    ctx = ssl.create_default_context(cafile=cafile) if cafile else ssl.create_default_context()

    head = urllib.request.urlopen(urllib.request.Request(url, method="HEAD"), context=ctx)
    final_url = head.geturl()
    size = int(head.headers["Content-Length"])

    class RangeReader(io.RawIOBase):
        def __init__(self) -> None:
            self.pos = 0

        def seekable(self) -> bool:
            return True

        def readable(self) -> bool:
            return True

        def tell(self) -> int:
            return self.pos

        def seek(self, offset: int, whence: int = 0) -> int:
            if whence == 0:
                self.pos = offset
            elif whence == 1:
                self.pos += offset
            else:
                self.pos = size + offset
            return self.pos

        def readinto(self, buf) -> int:
            n = min(len(buf), size - self.pos)
            if n <= 0:
                return 0
            req = urllib.request.Request(
                final_url, headers={"Range": f"bytes={self.pos}-{self.pos + n - 1}"})
            data = urllib.request.urlopen(req, context=ctx).read()
            buf[:len(data)] = data
            self.pos += len(data)
            return len(data)

    archive = zipfile.ZipFile(io.BufferedReader(RangeReader(), buffer_size=1 << 22))
    if wanted == ["--list"]:
        for info in archive.infolist():
            print(info.filename, info.file_size)
        return 0

    out_dir = os.path.expanduser(f"~/.local/share/godot/export_templates/{version}.stable")
    os.makedirs(out_dir, exist_ok=True)
    names = set(archive.namelist())
    for name in ["templates/version.txt"] + [w for w in wanted if w != "templates/version.txt"]:
        if name not in names:
            print(f"não encontrado no pacote: {name}", file=sys.stderr)
            return 1
        dest = os.path.join(out_dir, name.split("/")[-1])
        with archive.open(name) as src, open(dest, "wb") as dst:
            while True:
                chunk = src.read(1 << 22)
                if not chunk:
                    break
                dst.write(chunk)
        print(f"ok {name} -> {dest} ({os.path.getsize(dest)} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
