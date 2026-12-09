// Basecamp 0.4.x compatibility checks that need no Basecamp.
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ui = path.join(path.dirname(fileURLToPath(import.meta.url)), "..");

function filesUnder(dir, exts) {
  const out = [];
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) out.push(...filesUnder(p, exts));
    else if (exts.some((x) => e.name.endsWith(x))) out.push(p);
  }
  return out;
}

// Basecamp 0.4.1 (app/restricted/AllowedQtModules.h): of Qt's QML modules an app may
// import only QtQuick, QtQml, QtCore (with submodules), QML, Qt.labs.folderlistmodel and
// Qt.labs.qmlmodels. Anything else is "not installed" and the view fails to load.
const allowedQt = ["QtQuick", "QtQml", "QtCore", "QML", "Qt.labs.folderlistmodel", "Qt.labs.qmlmodels"];
const ok = (m) =>
  m.startsWith("Logos.") || allowedQt.some((a) => m === a || m.startsWith(a + "."));

test("basecamp 0.4: every QML import is on Basecamp's Qt module allowlist", () => {
  const bad = [];
  for (const f of filesUnder(path.join(ui, "qml"), [".qml", ".js"])) {
    const src = fs.readFileSync(f, "utf8");
    // `import Foo`, `import Foo 2.15`, `import Foo as F`, and Qt.createQmlObject strings.
    for (const m of src.matchAll(/(?:^|[;"'])\s*import\s+([A-Za-z][\w.]*)/gm)) {
      const mod = m[1];
      if (/^[a-z]/.test(mod)) continue;          // `import "lib/x.js" as X` style handled below
      if (!ok(mod)) bad.push(path.relative(ui, f) + ": " + mod);
    }
  }
  assert.deepEqual(bad, []);
});

test("basecamp 0.4: ui_qml icon is a 256x256 PNG", () => {
  const meta = JSON.parse(fs.readFileSync(path.join(ui, "metadata.json"), "utf8"));
  const b = fs.readFileSync(path.join(ui, meta.icon));
  assert.equal(b.subarray(1, 4).toString("latin1"), "PNG");
  assert.equal(b.readUInt32BE(16), 256);
  assert.equal(b.readUInt32BE(20), 256);
});

test("basecamp 0.4: both modules build with logos-module-builder 0.4.0", () => {
  for (const dir of ["freequencies-ui", "freequencies-core"]) {
    const flake = fs.readFileSync(path.join(ui, "..", dir, "flake.nix"), "utf8");
    assert.match(flake, /logos-module-builder\/0\.4\.0"/, dir);
  }
});

test("basecamp 0.4: freequencies_core reports the version in its metadata", () => {
  const core = path.join(ui, "..", "freequencies-core");
  const meta = JSON.parse(fs.readFileSync(path.join(core, "metadata.json"), "utf8"));
  const impl = fs.readFileSync(path.join(core, "src", "freequencies_core_impl.cpp"), "utf8");
  assert.ok(impl.includes(`return "${meta.version}";`), "coreVersion() != metadata version");
});
