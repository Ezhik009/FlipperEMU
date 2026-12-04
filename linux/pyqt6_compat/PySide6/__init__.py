"""Small PySide6 import/enum compatibility layer backed by Debian's PyQt6.

This lets the existing front panel run on Debian 12 i386, whose archive ships
PyQt6 but not PySide6. It is selected only by the Debian launcher.
"""
import sys

from PyQt6 import QtCore, QtGui, QtWidgets, QtNetwork, QtMultimedia

QtCore.Signal = QtCore.pyqtSignal
QtCore.Slot = QtCore.pyqtSlot

_enum_aliases = {
    "AlignCenter": ("AlignmentFlag", "AlignCenter"),
    "AlignHCenter": ("AlignmentFlag", "AlignHCenter"),
    "AlignLeft": ("AlignmentFlag", "AlignLeft"),
    "AlignTop": ("AlignmentFlag", "AlignTop"),
    "AlignVCenter": ("AlignmentFlag", "AlignVCenter"),
    "AltModifier": ("KeyboardModifier", "AltModifier"),
    "ArrowCursor": ("CursorShape", "ArrowCursor"),
    "BottomDockWidgetArea": ("DockWidgetArea", "BottomDockWidgetArea"),
    "ClickFocus": ("FocusPolicy", "ClickFocus"),
    "ControlModifier": ("KeyboardModifier", "ControlModifier"),
    "DefaultContextMenu": ("ContextMenuPolicy", "DefaultContextMenu"),
    "ElideRight": ("TextElideMode", "ElideRight"),
    "FastTransformation": ("TransformationMode", "FastTransformation"),
    "IgnoreAspectRatio": ("AspectRatioMode", "IgnoreAspectRatio"),
    "Key_Backspace": ("Key", "Key_Backspace"),
    "Key_Down": ("Key", "Key_Down"), "Key_Enter": ("Key", "Key_Enter"),
    "Key_Escape": ("Key", "Key_Escape"), "Key_Left": ("Key", "Key_Left"),
    "Key_Return": ("Key", "Key_Return"), "Key_Right": ("Key", "Key_Right"),
    "Key_Space": ("Key", "Key_Space"), "Key_Up": ("Key", "Key_Up"),
    "LeftButton": ("MouseButton", "LeftButton"),
    "LeftDockWidgetArea": ("DockWidgetArea", "LeftDockWidgetArea"),
    "MetaModifier": ("KeyboardModifier", "MetaModifier"),
    "MiterJoin": ("PenJoinStyle", "MiterJoin"),
    "MouseFocusReason": ("FocusReason", "MouseFocusReason"),
    "NoFocus": ("FocusPolicy", "NoFocus"),
    "NoPen": ("PenStyle", "NoPen"), "NoBrush": ("BrushStyle", "NoBrush"),
    "OddEvenFill": ("FillRule", "OddEvenFill"),
    "PointingHandCursor": ("CursorShape", "PointingHandCursor"),
    "QueuedConnection": ("ConnectionType", "QueuedConnection"),
    "RoundCap": ("PenCapStyle", "RoundCap"),
    "RoundJoin": ("PenJoinStyle", "RoundJoin"),
    "SolidLine": ("PenStyle", "SolidLine"),
    "SquareCap": ("PenCapStyle", "SquareCap"),
    "StrongFocus": ("FocusPolicy", "StrongFocus"),
    "TextWordWrap": ("TextFlag", "TextWordWrap"),
    "Tool": ("WindowType", "Tool"),
    "TopToolBarArea": ("ToolBarArea", "TopToolBarArea"),
    "transparent": ("GlobalColor", "transparent"),
    "WindingFill": ("FillRule", "WindingFill"),
    "WindowShortcut": ("ShortcutContext", "WindowShortcut"),
    "WindowStaysOnTopHint": ("WindowType", "WindowStaysOnTopHint"),
}
_NativeQt = QtCore.Qt
class _QtCompat:
    def __getattr__(self, name):
        if name in _enum_aliases:
            group, member = _enum_aliases[name]
            return getattr(getattr(_NativeQt, group), member)
        return getattr(_NativeQt, name)

QtCore.Qt = _QtCompat()

class _QIODevice(QtCore.QIODevice):
    ReadOnly = QtCore.QIODevice.OpenModeFlag.ReadOnly
QtCore.QIODevice = _QIODevice

class _QEvent:
    ToolTip = QtCore.QEvent.Type.ToolTip
    KeyPress = QtCore.QEvent.Type.KeyPress
    PaletteChange = QtCore.QEvent.Type.PaletteChange
QtCore.QEvent = _QEvent

class _QImage(QtGui.QImage):
    Format_ARGB32_Premultiplied = QtGui.QImage.Format.Format_ARGB32_Premultiplied
    Format_Mono = QtGui.QImage.Format.Format_Mono
    Format_RGB32 = QtGui.QImage.Format.Format_RGB32
QtGui.QImage = _QImage

class _QPainter(QtGui.QPainter):
    Antialiasing = QtGui.QPainter.RenderHint.Antialiasing
    SmoothPixmapTransform = QtGui.QPainter.RenderHint.SmoothPixmapTransform
    TextAntialiasing = QtGui.QPainter.RenderHint.TextAntialiasing
QtGui.QPainter = _QPainter

class _QLocalSocket(QtNetwork.QLocalSocket):
    ConnectedState = QtNetwork.QLocalSocket.LocalSocketState.ConnectedState
    UnconnectedState = QtNetwork.QLocalSocket.LocalSocketState.UnconnectedState
QtNetwork.QLocalSocket = _QLocalSocket

def _extend(module, name, aliases):
    base = getattr(module, name)
    values = {}
    for alias, (group, member) in aliases.items():
        values[alias] = getattr(getattr(base, group), member)
    setattr(module, name, type("_" + name, (base,), values))

_extend(QtCore, "QSettings", {"IniFormat": ("Format", "IniFormat")})
_extend(QtCore, "QProcess", {
    "FailedToStart": ("ProcessError", "FailedToStart"),
    "MergedChannels": ("ProcessChannelMode", "MergedChannels"),
    "NormalExit": ("ExitStatus", "NormalExit"),
    "NotRunning": ("ProcessState", "NotRunning"),
})
_extend(QtGui, "QFontDatabase", {"FixedFont": ("SystemFont", "FixedFont")})
_extend(QtGui, "QPalette", {"Base": ("ColorRole", "Base"),
                            "PlaceholderText": ("ColorRole", "PlaceholderText")})
_extend(QtGui, "QTextCursor", {"End": ("MoveOperation", "End")})
_extend(QtWidgets, "QDockWidget", {
    "NoDockWidgetFeatures": ("DockWidgetFeature", "NoDockWidgetFeatures"),
    "DockWidgetClosable": ("DockWidgetFeature", "DockWidgetClosable"),
})
_extend(QtWidgets, "QFrame", {"HLine": ("Shape", "HLine"),
                               "StyledPanel": ("Shape", "StyledPanel")})
_extend(QtWidgets, "QInputDialog", {"TextInput": ("InputMode", "TextInput")})
_extend(QtWidgets, "QMessageBox", {
    "AcceptRole": ("ButtonRole", "AcceptRole"),
    "Cancel": ("StandardButton", "Cancel"),
    "DestructiveRole": ("ButtonRole", "DestructiveRole"),
    "Yes": ("StandardButton", "Yes"),
})
_extend(QtWidgets, "QDialog", {"Accepted": ("DialogCode", "Accepted")})
_extend(QtWidgets, "QDialogButtonBox", {
    "Cancel": ("StandardButton", "Cancel"), "Ok": ("StandardButton", "Ok")})
_extend(QtWidgets, "QSizePolicy", {"Ignored": ("Policy", "Ignored"),
                                   "Preferred": ("Policy", "Preferred")})
_extend(QtWidgets, "QToolButton", {
    "InstantPopup": ("ToolButtonPopupMode", "InstantPopup")})

sys.modules[__name__ + ".QtCore"] = QtCore
sys.modules[__name__ + ".QtGui"] = QtGui
sys.modules[__name__ + ".QtWidgets"] = QtWidgets
sys.modules[__name__ + ".QtNetwork"] = QtNetwork
sys.modules[__name__ + ".QtMultimedia"] = QtMultimedia

__all__ = ["QtCore", "QtGui", "QtWidgets", "QtNetwork", "QtMultimedia"]
