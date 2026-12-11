// Spotlight: notes in the plain search (Mac: notes are found by their text, there is no Notes button). Loaded by Launcher.qml only while
// the notes module is on (the base never imports a module directly). find(q) -> [{ id, title, sub }], newest first.
import QtQuick
import "../modules/notes"

Item {   // an Item: Loader loads visual types only
  function find(q, n) {
    q = (q || "").trim().toLowerCase(); if (q.length < 2) return [];
    const out = [];
    for (const it of Notes.items) {
      const t = it.text || "", i = t.toLowerCase().indexOf(q);
      if (i < 0) continue;
      const title = (t.split("\n").find(l => l.trim() !== "") || it.id).replace(/^#+\s*/, "").trim();
      const line = t.substring(t.lastIndexOf("\n", i) + 1, (t.indexOf("\n", i) + 1 || t.length + 1) - 1).trim();
      out.push({ id: it.id, title, sub: line !== title ? line : "" });
      if (out.length >= n) break;
    }
    return out;
  }
  function reload() { Notes.reload() }
}
