.pragma library

var _shapes = [];
var _redo = [];
var _limit = 50;

function addShape(shape) {
    if (!shape) return;
    _shapes.push(shape);
    _redo = [];
    if (_shapes.length > _limit) _shapes.shift();
}

function undo() {
    if (_shapes.length === 0) return null;
    var s = _shapes.pop();
    _redo.push(s);
    if (_redo.length > _limit) _redo.shift();
    return s;
}

function redo() {
    if (_redo.length === 0) return null;
    var s = _redo.pop();
    if (_shapes.length >= _limit) _shapes.shift();
    _shapes.push(s);
    return s;
}

function canUndo() {
    return _shapes.length > 0;
}

function canRedo() {
    return _redo.length > 0;
}

function shapes() {
    return _shapes;
}

function clear() {
    _shapes = [];
    _redo = [];
}

function serialize() {
    try {
        return JSON.stringify(_shapes);
    } catch (e) {
        return "[]";
    }
}

function deserialize(text) {
    try {
        var a = JSON.parse(String(text || "[]"));
        if (Array.isArray(a)) {
            _shapes = a.slice(0, _limit);
            _redo = [];
        } else {
            _shapes = [];
            _redo = [];
        }
    } catch (e) {
        _shapes = [];
        _redo = [];
    }
    return _shapes;
}
