## [2.0.0.0] - 2026-12-18

### 🚀 Features
- **(quick-fix)** Add experimental Quick Fix engine (`TulipErrorInline.QuickFix.pas`) with master switch, per-rule toggles, hover Diff preview, optional confirmation dialog (`Apply / Cancel`), and undoable edits (`CreateUndoableWriter` + inline `Undo` button).
- **(quick-fix)** Support `E2003` (missing `uses` unit), `W1036` (initialize variable), `H2164` (remove unused variable), `E2029`/`E2066` (insert missing `;` before trailing comments), and local `{$WARN}`/`{$HINTS}` suppression.

### 🐛 Bug Fixes & Stability Hardening

- **(lifecycle)** Fix fatal Access Violation in `TTulipErrorInlineAddInOptions.DialogClosed` when the options dialog is accepted without instantiating the frame (`FFrame` is nil).
- **(ui/state)** Add self-healing mechanism to reset `FPaintErrorCount` after 2 seconds to eliminate permanent paint lockout / silent dead end.
- **(rendering)** Preserve `TCanvas` internal properties (`Font`, `Brush`, `Pen`) alongside Windows GDI `SaveDC`/`RestoreDC` to prevent editor visual corruption.
- **(rendering)** Add safety checks for `Canvas.Handle <> 0` and `SaveDC <> 0` to prevent `EInvalidOperation` on detached DCs.
- **(rendering)** Sanitize error messages in `SanitizeErrorText` by replacing line breaks (`#13#10`, `#10`, `#13`) with single spaces to fix malformed glyph boxes with `DT_SINGLELINE`.
- **(rendering)** Reset `FCodeLineWidth` in `BeginPaint` to guarantee clean state isolation across editor lines.
- **(registry)** Wrap registry write and read operations in `SaveSettings` and `LoadSettings` with comprehensive error guards to prevent IDE Options dialog crashes on restricted accounts.
- **(registration)** Add safety exception handlers in `Register` and `Unregister` to ensure safe cleanup during IDE shutdown/finalization.

## [1.0.0.3000] - 2026-09-14

### 🚀 Features

- *(core)* Add automated version verification system
- *(core)* Add automated version verification system
## [1.0.0.1] - 2026-09-14

### 🐛 Bug Fixes

- *(config)* Change ProjectID to net.tulipsoft.$(ModuleName)
