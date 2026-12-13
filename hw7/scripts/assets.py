#!/usr/bin/env python3
"""Export/import the existing Superset dashboard without changing its charts."""
import argparse
import getpass
import io
import os
from pathlib import Path
import zipfile

import requests
import yaml

ROOT = Path(__file__).resolve().parents[1]
TITLE = "user_kprozhkovaia"
DATASET = "ksenia_rozhkovaia"
DATABASE = "Cloudberry HW6"
SAFE_URI = "postgresql+psycopg2://team17@team-05-nn:5432/idp"
ARCHIVE = ROOT / "dashboard/dashboard.zip"
BASE = "http://127.0.0.1:" + os.getenv("HW7_PORT", "18117")


def authenticate():
    session = requests.Session()
    response = session.post(BASE + "/api/v1/security/login", json={
        "username": TITLE, "password": getpass.getpass("Superset password (not saved): "),
        "provider": "db", "refresh": True,
    }, timeout=30)
    response.raise_for_status()
    session.headers["Authorization"] = "Bearer " + response.json()["access_token"]
    return session


def find_dashboard(session):
    response = session.get(BASE + "/api/v1/dashboard/",
                           params={"q": "(page_size:100)"}, timeout=30)
    response.raise_for_status()
    matches = [d for d in response.json()["result"] if d.get("dashboard_title") == TITLE]
    if len(matches) > 1:
        raise RuntimeError("More than one dashboard with the requested title")
    return matches[0] if matches else None


def inspect_bundle(blob):
    """Keep the original asset UUIDs/layout; remove any stored DB credentials."""
    out = io.BytesIO()
    dashboards, datasets, charts, databases = [], [], [], []
    with zipfile.ZipFile(io.BytesIO(blob)) as src, zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as dst:
        if src.testzip() is not None:
            raise RuntimeError("Invalid ZIP")
        for entry in src.infolist():
            if entry.is_dir():
                continue
            path = Path(entry.filename)
            if path.is_absolute() or ".." in path.parts:
                raise RuntimeError("Unexpected ZIP path")
            data = src.read(entry)
            if path.suffix not in (".yaml", ".yml"):
                dst.writestr(entry.filename, data)
                continue
            obj = yaml.safe_load(data)
            if not isinstance(obj, dict):
                raise RuntimeError(f"Unexpected YAML: {path}")
            group = path.parent.name
            if group == "dashboards":
                dashboards.append(obj)
            elif "datasets" in path.parts:
                datasets.append(obj)
            elif group == "charts":
                charts.append(obj)
            elif group == "databases":
                if obj.get("database_name") != DATABASE:
                    raise RuntimeError("Unexpected database; refusing to export credentials")
                obj["sqlalchemy_uri"] = SAFE_URI
                for key in ("password", "encrypted_extra", "masked_encrypted_extra", "ssh_tunnel"):
                    value = obj.get(key)
                    if key != "password" and value not in (None, "", {}, "{}", []):
                        raise RuntimeError(f"Review database field {key} before publishing")
                    obj.pop(key, None)
                data = yaml.safe_dump(obj, sort_keys=False, allow_unicode=True).encode()
                databases.append(obj)
            dst.writestr(entry.filename, data)
    if len(dashboards) != 1 or dashboards[0].get("dashboard_title") != TITLE:
        raise RuntimeError("Export does not contain exactly the requested dashboard")
    if len(databases) != 1 or len(datasets) != 1 or datasets[0].get("table_name") != DATASET:
        raise RuntimeError("Export does not contain exactly the expected database and dataset")
    sql = datasets[0].get("sql")
    if not sql or not sql.strip().lower().startswith(("select", "with")):
        raise RuntimeError("Missing virtual dataset SQL")
    if len(charts) < 8:
        raise RuntimeError(f"Only {len(charts)} charts exported; expected at least eight")
    return out.getvalue(), dashboards[0], sql, charts


def capture(session, local_export=None):
    dashboard = find_dashboard(session)
    if dashboard is None:
        raise RuntimeError("Dashboard not found")
    if local_export:
        blob = Path(local_export).read_bytes()
    else:
        response = session.get(BASE + "/api/v1/dashboard/export/",
                               params={"q": f"!({dashboard['id']})"}, timeout=120)
        response.raise_for_status()
        blob = response.content
    bundle, definition, sql, charts = inspect_bundle(blob)
    ARCHIVE.parent.mkdir(exist_ok=True)
    ARCHIVE.write_bytes(bundle)
    (ROOT / "sql/dataset.sql").write_text(sql.strip().rstrip(";") + ";\n")
    lines = [f"Dashboard: {TITLE}", f"ID: {dashboard['id']}",
             f"UUID: {definition.get('uuid')}", f"Published: {dashboard.get('published')}",
             f"Dataset: {DATASET}", f"Charts: {len(charts)}"]
    lines += [f"{c.get('slice_name')} | {c.get('viz_type')}" for c in charts]
    (ROOT / "results/dashboard.txt").write_text("\n".join(lines) + "\n")
    print("\n".join(lines))
    print("Dashboard export saved (DB URI contains no password).")


def restore(session):
    if not ARCHIVE.is_file():
        raise RuntimeError("Missing dashboard/dashboard.zip; run capture.sh on the original instance")
    _, definition, _, _ = inspect_bundle(ARCHIVE.read_bytes())
    existing = find_dashboard(session)
    if existing:
        if existing.get("uuid") != definition.get("uuid"):
            raise RuntimeError("Same title but different UUID; no overwrite performed")
        print("Dashboard already exists; no changes made.")
        return
    response = session.get(BASE + "/api/v1/security/csrf_token/", timeout=30)
    response.raise_for_status()
    session.headers.update({"X-CSRFToken": response.json()["result"], "Referer": BASE + "/"})
    with ARCHIVE.open("rb") as stream:
        response = session.post(BASE + "/api/v1/dashboard/import/",
                                files={"formData": (ARCHIVE.name, stream, "application/zip")},
                                data={"overwrite": "false"}, timeout=120)
    if not response.ok:
        raise RuntimeError(f"Dashboard import failed (HTTP {response.status_code}). Review server log; no overwrite requested.")
    if not find_dashboard(session):
        raise RuntimeError("Import returned success but dashboard not found")
    print("Dashboard imported. Open Superset to verify its charts.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["capture", "restore"])
    parser.add_argument("--from-zip", help="Optional original UI export instead of API download")
    args = parser.parse_args()
    session = authenticate()
    if args.action == "capture":
        capture(session, args.from_zip)
    else:
        restore(session)
