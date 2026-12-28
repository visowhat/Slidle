// Regenerate the files served by nginx gzip_static after each Godot export.
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');

const dist = path.join(__dirname, '..', 'dist');
for (const ext of ['html', 'js', 'pck', 'wasm', 'audio.worklet.js', 'audio.position.worklet.js']) {
    const file = path.join(dist, `index.${ext}`);
    const original = fs.readFileSync(file);
    const gz = zlib.gzipSync(original, { level: 9 });
    fs.writeFileSync(file + '.gz', gz);
    if (!zlib.gunzipSync(fs.readFileSync(file + '.gz')).equals(original)) {
        throw new Error(`Compression mismatch: ${file}`);
    }
    console.log(`index.${ext}: ${original.length} -> ${gz.length}`);
}
