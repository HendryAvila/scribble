import QtQuick
import qs.Commons
import "AnnotationModel.js" as AM

Item {
    id: root
    property string tool: "p"
    property color currentColor: Color.accent
    property int strokeWidth: 4
    property var bgImage
    signal textRequested(point pos)
    signal pickerRequested(point pos)

    property var _dragFrom: null
    property var _dragTo: null
    property var _penPoints: []
    property bool _dragging: false
    property var _pixelateImages: ({})

    Connections { target: bgImage ? bgImage : null; function onStatusChanged(){ _bgCached=false; cacheBgIfNeeded(); canvas.requestPaint() } }
    onWidthChanged: { _bgCached=false; Qt.callLater(function(){cacheBgIfNeeded(); canvas.requestPaint()}) }
    onHeightChanged: { _bgCached=false; Qt.callLater(function(){cacheBgIfNeeded(); canvas.requestPaint()}) }

    function hasShapes() {
        return AM.shapes().length > 0;
    }

    function sampleColorAt(x, y) {
        if (!bgImage || bgImage.status !== Image.Ready) return null
        // Use helperCanvas to sample 1px
        try {
            helperCanvas.width = 1; helperCanvas.height = 1
            var hctx = helperCanvas.getContext("2d"); hctx.clearRect(0,0,1,1)
            // drawImage(bgImage, sx,sy,1,1, 0,0,1,1) then getImageData
            var sx = Math.max(0, Math.min(x, bgImage.width-1))
            var sy = Math.max(0, Math.min(y, bgImage.height-1))
            hctx.drawImage(bgImage, sx, sy, 1, 1, 0, 0, 1, 1)
            var d = hctx.getImageData(0,0,1,1).data
            return Qt.rgba(d[0]/255,d[1]/255,d[2]/255,d[3]/255)
        } catch(e) { return null }
    }

    function clearAll() {
        AM.clear();
        _pixelateImages = {};
        _dragFrom = null;
        _dragTo = null;
        _penPoints = [];
        _dragging = false;
        canvas.requestPaint();
    }

    function requestRepaint() {
        canvas.requestPaint();
    }

    function doUndo() {
        AM.undo();
        canvas.requestPaint();
    }

    function doRedo() {
        AM.redo();
        canvas.requestPaint();
    }

    function drawShape(ctx, s) {
        if (!s || !s.tool) return;
        var t = s.tool;
        if (t === "pen" || t === "highlighter") {
            var pts = s.points;
            if (!pts || pts.length < 2) return;
            ctx.save();
            ctx.strokeStyle = s.color;
            ctx.lineWidth = s.width;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            if (t === "highlighter") ctx.globalAlpha = 0.35;
            ctx.beginPath();
            ctx.moveTo(pts[0][0], pts[0][1]);
            for (var i = 1; i < pts.length; i++) ctx.lineTo(pts[i][0], pts[i][1]);
            ctx.stroke();
            ctx.restore();
        } else if (t === "arrow") {
            var f = s.from, to = s.to;
            if (!f || !to) return;
            ctx.save();
            ctx.strokeStyle = s.color;
            ctx.fillStyle = s.color;
            ctx.lineWidth = s.width;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            ctx.beginPath();
            ctx.moveTo(f[0], f[1]);
            ctx.lineTo(to[0], to[1]);
            ctx.stroke();
            var ang = Math.atan2(to[1] - f[1], to[0] - f[0]);
            var sz = s.width * 4;
            var p1x = to[0] - Math.cos(ang - Math.PI / 6) * sz;
            var p1y = to[1] - Math.sin(ang - Math.PI / 6) * sz;
            var p2x = to[0] - Math.cos(ang + Math.PI / 6) * sz;
            var p2y = to[1] - Math.sin(ang + Math.PI / 6) * sz;
            ctx.beginPath();
            ctx.moveTo(to[0], to[1]);
            ctx.lineTo(p1x, p1y);
            ctx.lineTo(p2x, p2y);
            ctx.closePath();
            ctx.fill();
            ctx.restore();
        } else if (t === "rect") {
            var rf = s.from, rt = s.to;
            if (!rf || !rt) return;
            ctx.save();
            ctx.strokeStyle = s.color;
            ctx.lineWidth = s.width;
            ctx.strokeRect(rf[0], rf[1], rt[0] - rf[0], rt[1] - rf[1]);
            ctx.restore();
        } else if (t === "pixelate") {
            if (s.dataUrl && _pixelateImages[s.dataUrl] && _pixelateImages[s.dataUrl].status === Image.Ready) {
                var px = Math.min(s.from[0], s.to[0]);
                var py = Math.min(s.from[1], s.to[1]);
                var pw = Math.abs(s.to[0] - s.from[0]);
                var ph = Math.abs(s.to[1] - s.from[1]);
                ctx.drawImage(_pixelateImages[s.dataUrl], px, py, pw, ph);
            } else if (s.dataUrl) {
                if (!_pixelateImages[s.dataUrl]) {
                    var img = Qt.createQmlObject('import QtQuick; Image { source: "' + s.dataUrl + '"; visible: false }', root);
                    img.statusChanged.connect(function() { if (img.status === Image.Ready) canvas.requestPaint(); });
                    _pixelateImages[s.dataUrl] = img;
                }
            }
        } else if (t === "text") {
            if (!s.text) return;
            ctx.save();
            ctx.fillStyle = s.color;
            var px2 = s.at ? s.at[0] : 0;
            var py2 = s.at ? s.at[1] : 0;
            var sz2 = s.fontPx ? s.fontPx : Math.max(16, s.width * 6);
            var fam = "monospace";
            try { if (Style && Style.font && Style.font.family) fam = Style.font.family; } catch (e) {}
            ctx.font = sz2 + "px " + fam;
            ctx.fillText(s.text, px2, py2);
            ctx.restore();
        }
    }

    function pixelateCurrent(from, to) {
        var x = Math.round(Math.min(from[0], to[0]));
        var y = Math.round(Math.min(from[1], to[1]));
        var w = Math.round(Math.abs(to[0] - from[0]));
        var h = Math.round(Math.abs(to[1] - from[1]));
        if (w < 2 || h < 2) return "";
        x = Math.max(0, Math.min(x, canvas.width - 1));
        y = Math.max(0, Math.min(y, canvas.height - 1));
        w = Math.min(w, canvas.width - x);
        h = Math.min(h, canvas.height - y);
        if (w < 2 || h < 2) return "";
        var ctx = canvas.getContext("2d");
        var img;
        try { img = ctx.getImageData(x, y, w, h); } catch (e) { return ""; }
        var data = img.data;
        var bs = 12;
        for (var by = 0; by < h; by += bs) {
            for (var bx = 0; bx < w; bx += bs) {
                var bw = Math.min(bs, w - bx);
                var bh = Math.min(bs, h - by);
                var r = 0, g = 0, b = 0, a = 0, cnt = 0;
                for (var yy = 0; yy < bh; yy++) for (var xx = 0; xx < bw; xx++) {
                    var idx = ((by + yy) * w + (bx + xx)) * 4;
                    r += data[idx]; g += data[idx+1]; b += data[idx+2]; a += data[idx+3]; cnt++;
                }
                if (cnt === 0) continue;
                r = Math.round(r / cnt); g = Math.round(g / cnt); b = Math.round(b / cnt); a = Math.round(a / cnt);
                for (var yy2 = 0; yy2 < bh; yy2++) for (var xx2 = 0; xx2 < bw; xx2++) {
                    var idx2 = ((by + yy2) * w + (bx + xx2)) * 4;
                    data[idx2] = r; data[idx2+1] = g; data[idx2+2] = b; data[idx2+3] = a;
                }
            }
        }
        ctx.putImageData(img, x, y);
        // generate rect-sized dataUrl via helper canvas
        var url = "";
        try {
            helperCanvas.width = w;
            helperCanvas.height = h;
            var hctx = helperCanvas.getContext("2d");
            hctx.clearRect(0, 0, w, h);
            hctx.putImageData(img, 0, 0);
            url = helperCanvas.toDataURL("image/png");
        } catch (e2) {
            // fallback: entire canvas dataUrl (still allows close path, replay approximate)
            try { url = canvas.toDataURL("image/png"); } catch (e3) {}
        }
        return url;
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d");
            if (root._dragging && (root.tool==="p" || root.tool==="h") && _bgCached) {
                ctx.clearRect(0, 0, width, height);
                try { ctx.drawImage(bgCacheCanvas, 0, 0, width, height) } catch(e) { if (root.bgImage && root.bgImage.status===Image.Ready) try{ctx.drawImage(root.bgImage,0,0,width,height)}catch(e2){} }
            } else {
                ctx.clearRect(0, 0, width, height);
            }
            if (root.bgImage && root.bgImage.status === Image.Ready) {
                try { ctx.drawImage(root.bgImage, 0, 0, width, height); } catch (e) {}
            }
            var shapes = AM.shapes();
            for (var i = 0; i < shapes.length; i++) drawShape(ctx, shapes[i]);
            if (root._dragging && root._dragFrom && root._dragTo) {
                var toolNow = root.tool;
                if (toolNow === "pen" || toolNow === "highlighter") {
                    var pts = root._penPoints;
                    if (pts.length >= 2) drawShape(ctx, { tool: toolNow, color: root.currentColor, width: root.strokeWidth, points: pts });
                } else if (toolNow === "arrow" || toolNow === "rect" || toolNow === "pixelate") {
                    if (toolNow === "pixelate") {
                        ctx.save();
                        ctx.strokeStyle = root.currentColor;
                        ctx.lineWidth = 1;
                        try { ctx.setLineDash([6, 4]); } catch (e2) {}
                        var rx = Math.min(root._dragFrom[0], root._dragTo[0]);
                        var ry = Math.min(root._dragFrom[1], root._dragTo[1]);
                        var rw = Math.abs(root._dragTo[0] - root._dragFrom[0]);
                        var rh = Math.abs(root._dragTo[1] - root._dragFrom[1]);
                        ctx.strokeRect(rx, ry, rw, rh);
                        ctx.restore();
                    } else {
                        drawShape(ctx, { tool: toolNow, color: root.currentColor, width: root.strokeWidth, from: root._dragFrom, to: root._dragTo });
                    }
                }
            }
        }
    }

    // bg cache: when bgImage ready, copy it once to bgCacheCanvas at canvas size
    Canvas {
        id: bgCacheCanvas
        visible: false
        width: canvas.width
        height: canvas.height
    }
    property bool _bgCached: false
    function cacheBgIfNeeded() {
        if (!bgImage || bgImage.status !== Image.Ready || canvas.width<2 || _bgCached) return
        try { bgCacheCanvas.width = canvas.width; bgCacheCanvas.height = canvas.height
              var c2 = bgCacheCanvas.getContext("2d"); c2.clearRect(0,0,bgCacheCanvas.width,bgCacheCanvas.height)
              c2.drawImage(bgImage, 0, 0, canvas.width, canvas.height); _bgCached = true } catch(e) {}
    }

    Canvas {
        id: helperCanvas
        visible: false
        width: 1
        height: 1
    }

    MouseArea {
        id: drawArea
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: false
        propagateComposedEvents: true
        acceptedButtons: Qt.LeftButton
        onPressed: function(mouse) {
            // picker mode: sample bg instead of drawing
if (root._pickerArmed) { root.pickerRequested(Qt.point(mouse.x, mouse.y)); return }
            if (root.tool === "t") {
                root.textRequested(Qt.point(mouse.x, mouse.y));
                return;
            }
            root._dragging = true;
            root._dragFrom = [mouse.x, mouse.y];
            root._dragTo = [mouse.x, mouse.y];
            if (root.tool === "p" || root.tool === "h") root._penPoints = [[mouse.x, mouse.y]];
            else root._penPoints = [];
            canvas.requestPaint();
        }
        property bool _paintQueued: false
        function queuePaint() {
            if (_paintQueued) return
            _paintQueued = true
            Qt.callLater(function(){ _paintQueued = false; canvas.requestPaint() })
        }
        onPositionChanged: function(mouse) {
            if (!root._dragging) return
            var nx = mouse.x, ny = mouse.y
            if (root.tool === "p" || root.tool === "h") {
                // coalesce trivial moves
                if (_penPoints.length>0 && Math.hypot(nx-_penPoints[_penPoints.length-1][0], ny-_penPoints[_penPoints.length-1][1])<1.5) { root._dragTo=[nx,ny]; return }
                _penPoints.push([nx, ny])
            }
            root._dragTo = [nx, ny]
            queuePaint()
        }
        onReleased: function(mouse) {
            if (!root._dragging) return;
            root._dragging = false;
            var from = root._dragFrom;
            var to = [mouse.x, mouse.y];
            root._dragFrom = null;
            root._dragTo = null;
            if (root.tool === "p" || root.tool === "h") {
                var pts = root._penPoints;
                root._penPoints = [];
                if (pts.length >= 2) {
                    AM.addShape({ tool: root.tool === "h" ? "highlighter" : "pen", color: root.currentColor, width: root.strokeWidth, points: pts });
                }
            } else if (root.tool === "a") {
                if (from && to && (from[0] !== to[0] || from[1] !== to[1])) {
                    AM.addShape({ tool: "arrow", color: root.currentColor, width: root.strokeWidth, from: from, to: to });
                }
            } else if (root.tool === "r") {
                if (from && to && (from[0] !== to[0] || from[1] !== to[1])) {
                    AM.addShape({ tool: "rect", color: root.currentColor, width: root.strokeWidth, from: from, to: to });
                }
            } else if (root.tool === "b") {
                if (from && to) {
                    canvas.requestPaint();
                    var f = from, t2 = to;
                    Qt.callLater(function() {
                        var url = root.pixelateCurrent(f, t2);
                        AM.addShape({ tool: "pixelate", from: f, to: t2, dataUrl: url });
                        if (url && !_pixelateImages[url]) {
                            var img = Qt.createQmlObject('import QtQuick; Image { source: "' + url + '"; visible: false }', root);
                            img.statusChanged.connect(function() { canvas.requestPaint(); });
                            _pixelateImages[url] = img;
                        }
                        canvas.requestPaint();
                    });
                    return;
                }
            }
            root._penPoints = [];
            canvas.requestPaint();
        }
    }
}
