#!/usr/bin/env python3
"""
EDURA MCP Server (Model Context Protocol - JSON-RPC 2.0)

Allows any MCP client (Antigravity, Claude Desktop, Cursor, etc.) to push
subjects (mapel), learning materials, and quizzes (including SNBT, Prediksi SNBT,
and Simulasi TKA) into a local bundle JSON that the EDURA Android APK can pull.

Usage:
  1. Stdio MCP mode (for MCP clients):
       python3 mcp_server/edura_mcp_server.py
  2. HTTP bundle server mode (for APK pull sync over Wi-Fi):
       python3 mcp_server/edura_mcp_server.py --http 8765
"""

import argparse
import http.server
import json
import os
import sys
import uuid
from datetime import datetime, timezone

BUNDLE_PATH = os.environ.get(
    "EDURA_BUNDLE_PATH",
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "edura_content.json"),
)


def load_bundle():
    if os.path.exists(BUNDLE_PATH):
        with open(BUNDLE_PATH, "r", encoding="utf-8") as f:
            return json.load(f)
    return {"subjects": [], "materials": [], "quizzes": [], "updated_at": now_iso()}


def save_bundle(bundle):
    bundle["updated_at"] = now_iso()
    os.makedirs(os.path.dirname(os.path.abspath(BUNDLE_PATH)), exist_ok=True)
    with open(BUNDLE_PATH, "w", encoding="utf-8") as f:
        json.dump(bundle, f, ensure_ascii=False, indent=2)


def now_iso():
    return datetime.now(timezone.utc).isoformat()


def slug_id(prefix, text):
    safe = "".join(c.lower() if c.isalnum() else "_" for c in text).strip("_")
    while "__" in safe:
        safe = safe.replace("__", "_")
    return f"{prefix}_{safe or uuid.uuid4().hex[:8]}"


TOOLS = [
    {
        "name": "push_subject",
        "description": "Tambah atau perbarui mata pelajaran (mapel) di EDURA.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "name": {"type": "string"},
                "category": {"type": "string", "default": "Akademik"},
                "description": {"type": "string", "default": ""},
            },
            "required": ["name"],
        },
    },
    {
        "name": "push_material",
        "description": "Push materi pembelajaran baru ke bundle EDURA.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "title": {"type": "string"},
                "subject_id": {"type": "string"},
                "education_level": {"type": "string", "default": "SMA"},
                "difficulty": {"type": "string", "default": "Menengah"},
                "description": {"type": "string", "default": ""},
                "content": {"type": "string"},
                "summary": {"type": "string", "default": ""},
                "estimated_minutes": {"type": "integer", "default": 15},
            },
            "required": ["title", "subject_id", "content"],
        },
    },
    {
        "name": "push_quiz",
        "description": "Push paket kuis & soal (bisa untuk SNBT, Prediksi SNBT, atau Simulasi TKA).",
        "inputSchema": {
            "type": "object",
            "properties": {
                "title": {"type": "string"},
                "subject_id": {"type": "string", "default": "subj_matematika"},
                "education_level": {"type": "string", "default": "SMA"},
                "difficulty": {"type": "string", "default": "Menengah"},
                "description": {"type": "string", "default": ""},
                "time_limit_minutes": {"type": "integer"},
                "questions": {
                    "type": "array",
                    "items": {
                        "type": "object",
                        "properties": {
                            "type": {"type": "string", "default": "multiple_choice"},
                            "prompt": {"type": "string"},
                            "options": {"type": "array", "items": {"type": "string"}},
                            "correct_index": {"type": "integer"},
                            "explanation": {"type": "string", "default": ""},
                        },
                        "required": ["prompt", "options", "correct_index"],
                    },
                },
            },
            "required": ["title", "questions"],
        },
    },
    {
        "name": "list_content",
        "description": "Lihat ringkasan isi bundle EDURA saat ini.",
        "inputSchema": {"type": "object", "properties": {}},
    },
    {
        "name": "export_bundle",
        "description": "Export seluruh JSON bundle untuk ditempel atau ditarik oleh APK EDURA.",
        "inputSchema": {"type": "object", "properties": {}},
    },
]


def call_tool(name, args):
    bundle = load_bundle()
    if name == "push_subject":
        item = {
            "id": slug_id("subj", args["name"]),
            "name": args["name"].strip(),
            "category": args.get("category", "Akademik"),
            "description": args.get("description", ""),
        }
        bundle["subjects"] = [s for s in bundle["subjects"] if s["id"] != item["id"]]
        bundle["subjects"].append(item)
        save_bundle(bundle)
        return f"Mapel '{item['name']}' tersimpan dengan ID {item['id']}."

    if name == "push_material":
        item = {
            "id": slug_id("mat", args["title"]),
            "subject_id": args["subject_id"],
            "education_level": args.get("education_level", "SMA"),
            "difficulty": args.get("difficulty", "Menengah"),
            "title": args["title"].strip(),
            "description": args.get("description", ""),
            "content": args["content"],
            "summary": args.get("summary", ""),
            "estimated_minutes": int(args.get("estimated_minutes", 15)),
        }
        bundle["materials"] = [m for m in bundle["materials"] if m["id"] != item["id"]]
        bundle["materials"].append(item)
        save_bundle(bundle)
        return f"Materi '{item['title']}' tersimpan ({item['id']})."

    if name == "push_quiz":
        qid = slug_id("qz", args["title"])
        item = {
            "id": qid,
            "subject_id": args.get("subject_id", "subj_matematika"),
            "education_level": args.get("education_level", "SMA"),
            "difficulty": args.get("difficulty", "Menengah"),
            "title": args["title"].strip(),
            "description": args.get("description", ""),
            "time_limit_minutes": args.get("time_limit_minutes"),
            "questions": args.get("questions", []),
        }
        bundle["quizzes"] = [q for q in bundle["quizzes"] if q["id"] != qid]
        bundle["quizzes"].append(item)
        save_bundle(bundle)
        return f"Kuis '{item['title']}' tersimpan dengan {len(item['questions'])} soal ({qid})."

    if name == "list_content":
        return json.dumps(
            {
                "subjects": len(bundle["subjects"]),
                "materials": len(bundle["materials"]),
                "quizzes": len(bundle["quizzes"]),
                "bundle_path": BUNDLE_PATH,
                "updated_at": bundle.get("updated_at"),
            },
            indent=2,
        )

    if name == "export_bundle":
        return json.dumps(bundle, ensure_ascii=False, indent=2)

    raise ValueError(f"Unknown tool: {name}")


def run_stdio_server():
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            req = json.loads(line)
        except json.JSONDecodeError:
            continue
        req_id = req.get("id")
        method = req.get("method", "")
        params = req.get("params") or {}

        if method == "initialize":
            resp = {
                "jsonrpc": "2.0",
                "id": req_id,
                "result": {
                    "protocolVersion": "2024-11-05",
                    "capabilities": {"tools": {}},
                    "serverInfo": {"name": "edura-mcp", "version": "1.0.0"},
                },
            }
        elif method == "tools/list":
            resp = {"jsonrpc": "2.0", "id": req_id, "result": {"tools": TOOLS}}
        elif method == "tools/call":
            try:
                text = call_tool(params.get("name", ""), params.get("arguments") or {})
                resp = {
                    "jsonrpc": "2.0",
                    "id": req_id,
                    "result": {"content": [{"type": "text", "text": text}]},
                }
            except Exception as e:
                resp = {
                    "jsonrpc": "2.0",
                    "id": req_id,
                    "error": {"code": -32000, "message": str(e)},
                }
        elif req_id is None:
            continue
        else:
            resp = {"jsonrpc": "2.0", "id": req_id, "result": {}}

        sys.stdout.write(json.dumps(resp) + "\n")
        sys.stdout.flush()


class BundleHandler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path in ("/", "/bundle.json"):
            bundle = load_bundle()
            body = json.dumps(bundle, ensure_ascii=False, indent=2).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Access-Control-Allow-Origin", "*")
            self.end_headers()
            self.wfile.write(body)
        else:
            self.send_response(404)
            self.end_headers()

    def log_message(self, format, *args):
        print(f"[EDURA MCP HTTP] {self.address_string()} - {format % args}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--http", type=int, help="Serve bundle.json over HTTP on given port")
    args = parser.parse_args()
    if args.http:
        server = http.server.ThreadingHTTPServer(("0.0.0.0", args.http), BundleHandler)
        print(f"EDURA MCP HTTP bundle server listening on http://0.0.0.0:{args.http}/bundle.json")
        server.serve_forever()
    else:
        run_stdio_server()
