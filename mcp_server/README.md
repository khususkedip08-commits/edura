# EDURA MCP Server

Server **Model Context Protocol (MCP)** untuk mengirim (`push`) mata pelajaran, materi, dan soal kuis (**SNBT**, **Prediksi SNBT**, **Simulasi TKA**) ke aplikasi Android **EDURA**.

## Mode 1: MCP Client (stdio)
Tambahkan ke konfigurasi MCP client Anda:
```json
{
  "mcpServers": {
    "edura": {
      "command": "python3",
      "args": ["/path/ke/edura/mcp_server/edura_mcp_server.py"]
    }
  }
}
```

Tools tersedia:
- `push_subject` — tambah/update mata pelajaran
- `push_material` — tambah/update materi pembelajaran
- `push_quiz` — tambah/update paket kuis & soal (sertakan kata `SNBT`, `Prediksi SNBT`, atau `TKA` di judul agar otomatis masuk tab yang sesuai)
- `list_content` — cek jumlah konten saat ini
- `export_bundle` — export JSON bundle untuk di-import ke APK

## Mode 2: Server HTTP untuk Sinkronisasi Wi-Fi ke APK
```bash
python3 mcp_server/edura_mcp_server.py --http 8765
```
Lalu di aplikasi **EDURA → Tentang / SNBT & TKA → Sinkronisasi MCP**, masukkan:
```
http://<IP-KOMPUTER>:8765/bundle.json
```
