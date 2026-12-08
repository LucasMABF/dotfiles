pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"
import "../state"

Singleton {
    id: root

    property string downloadsDir: ThemeService.homeDir + "/Downloads"
    property var recentItems: []
    property int totalCount: 0

    readonly property string _scanScript: "
import json, os, subprocess, time
dl = os.path.expanduser('~/Downloads')
try:
    out = subprocess.check_output(['xdg-user-dir', 'DOWNLOAD'], text=True, stderr=subprocess.DEVNULL).strip()
    if out and os.path.isdir(out):
        dl = out
except Exception:
    pass

SKIP_SUFFIXES = ('.part', '.crdownload', '.tmp', '.download', '.partial')
IMG_EXT = {'.png', '.jpg', '.jpeg', '.webp', '.svg', '.gif', '.bmp', '.avif'}
PDF_EXT = {'.pdf'}
ARC_EXT = {'.zip', '.tar', '.gz', '.tgz', '.xz', '.bz2', '.7z', '.rar', '.zst', '.iso', '.AppImage'.lower(), '.pkg'}
VID_EXT = {'.mp4', '.mkv', '.webm', '.mov', '.avi', '.m4v'}
AUD_EXT = {'.mp3', '.flac', '.wav', '.ogg', '.m4a', '.opus', '.aac'}
COD_EXT = {'.py', '.js', '.ts', '.qml', '.lua', '.json', '.md', '.sh', '.rs', '.go', '.c', '.cpp', '.h', '.html', '.css', '.toml', '.yaml', '.yml'}
DOC_EXT = {'.txt', '.doc', '.docx', '.odt', '.xls', '.xlsx', '.csv', '.ppt', '.pptx', '.epub'}

def fmt_size(b):
    if b < 1024:
        return f'{b} B'
    if b < 1024 * 1024:
        return f'{b / 1024:.0f} KB'
    if b < 1024 * 1024 * 1024:
        return f'{b / (1024 * 1024):.1f} MB'
    return f'{b / (1024 * 1024 * 1024):.1f} GB'

def fmt_age(now, mt):
    d = max(0, int(now - mt))
    if d < 45:
        return 'now'
    if d < 3600:
        return f'{d // 60}m'
    if d < 86400:
        return f'{d // 3600}h'
    return f'{d // 86400}d'

entries = []
now = time.time()
if os.path.isdir(dl):
    try:
        for sc in os.scandir(dl):
            name = sc.name
            if not name or name.startswith('.'):
                continue
            nl = name.lower()
            if any(nl.endswith(s) for s in SKIP_SUFFIXES):
                continue
            try:
                st = sc.stat()
            except OSError:
                continue
            is_dir = sc.is_dir()
            _, ext = os.path.splitext(nl)
            if is_dir:
                kind = 'folder'
                badge = 'DIR'
            elif ext in IMG_EXT:
                kind = 'image'
                badge = (ext[1:].upper() or 'IMG')[:4]
            elif ext in PDF_EXT:
                kind = 'pdf'
                badge = 'PDF'
            elif ext in ARC_EXT:
                kind = 'archive'
                badge = (ext[1:].upper() or 'ARC')[:4]
            elif ext in VID_EXT:
                kind = 'video'
                badge = (ext[1:].upper() or 'VID')[:4]
            elif ext in AUD_EXT:
                kind = 'audio'
                badge = (ext[1:].upper() or 'AUD')[:4]
            elif ext in COD_EXT:
                kind = 'code'
                badge = (ext[1:].upper() or 'CODE')[:4]
            elif ext in DOC_EXT:
                kind = 'doc'
                badge = (ext[1:].upper() or 'DOC')[:4]
            else:
                kind = 'file'
                badge = (ext[1:].upper() if ext else 'FILE')[:4]
            entries.append({
                'name': name,
                'path': sc.path,
                'kind': kind,
                'badge': badge,
                'mtime': st.st_mtime,
                'relTime': fmt_age(now, st.st_mtime),
                'sizeStr': 'Folder' if is_dir else fmt_size(st.st_size),
            })
    except OSError:
        pass

entries.sort(key=lambda x: x['mtime'], reverse=True)
print(json.dumps({
    'dir': dl,
    'totalCount': len(entries),
    'items': entries[:5],
}))
"

    function refresh() {
        if (!scanProc.running) {
            scanProc.running = true;
        }
    }

    function openFile(filePath) {
        if (!filePath) return;
        ShellState.closeDownloadsFan();
        ShellState.hideDockReveal();
        Quickshell.execDetached(["uwsm-app", "--", "xdg-open", String(filePath)]);
    }

    function revealInFiles(filePath) {
        if (!filePath) return;
        ShellState.closeDownloadsFan();
        ShellState.hideDockReveal();
        Quickshell.execDetached(["uwsm-app", "--", "nautilus", "--select", String(filePath)]);
    }

    function openFolder() {
        ShellState.closeDownloadsFan();
        ShellState.hideDockReveal();
        Quickshell.execDetached(["uwsm-app", "--", "nautilus", root.downloadsDir]);
    }

    Component.onCompleted: refresh()

    Connections {
        target: ShellState
        function onDownloadsFanOpenChanged() {
            if (ShellState.downloadsFanOpen) {
                root.refresh();
            }
        }
    }

    // Refresh only while the Fan is open (0% CPU in idle; catches newly completed downloads live)
    Timer {
        interval: 2500
        repeat: true
        running: ShellState.downloadsFanOpen || ShellState.dockTouchRevealed
        onTriggered: root.refresh()
    }

    Process {
        id: scanProc
        command: ["python3", "-c", root._scanScript]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text);
                    if (data.dir) root.downloadsDir = String(data.dir);
                    root.totalCount = Number(data.totalCount || 0);
                    root.recentItems = data.items || [];
                } catch (e) {}
            }
        }
    }
}
