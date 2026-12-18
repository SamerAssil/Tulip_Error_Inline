{*******************************************************}
{                                                       }
{             TULIP ERROR INLINE PLUGIN                 }
{                                                       }
{               Samer Assil - 2026                      }
{                                                       }
{              samerassil@gmail.com                     }
{          https://github.com/SAMERASSIL                }
{                                                       }
{*******************************************************}

unit TulipErrorInline.main;

interface

uses
  System.SysUtils, System.Classes, System.Types, System.SyncObjs, System.Diagnostics, System.Win.Registry, Vcl.Graphics, Winapi.Windows,
  Winapi.Messages, Vcl.Controls, System.StrUtils, Vcl.Forms, Vcl.Dialogs, Vcl.ExtCtrls, Vcl.StdCtrls, System.Math,
  System.Generics.Collections, Vcl.GraphUtil,
  ToolsAPI, ToolsAPI.Editor, ToolsAPI.AI,
  Tulip.FluentMotion.VCL.Types,
  TulipErrorInline.common,
  TulipErrorInline.QuickFix;

type
  TInlineHoverButton = (hbNone, hbBody, hbCopy, hbAI, hbSearch, hbFix, hbUndo);

  TPaintedErrorHit = record
    LineRect: TRect;
    PillRect: TRect;
    CopyRect: TRect;
    AIRect: TRect;
    SearchRect: TRect;
    FixRect: TRect;
    UndoRect: TRect;
    IsTruncated: Boolean;
  end;

  TAIResponseCallback = reference to procedure(const AMessage: string; const ARequestID: TGUID; const AIsError: Boolean);

  { Lightweight, thread-safe notifier for RAD Studio Smart CodeInsight (ToolsAPI.AI) }
  TTulipAINotifier = class(TNotifierObject, IOTAAIServicesNotifier)
  private
    FDetached: Integer; // 0 = active, 1 = detached (atomic via TInterlocked)
    FLock: TCriticalSection;
    FOnResponse: TAIResponseCallback;
    procedure DispatchResponse(const AMessage: string; const ARequestID: TGUID; const AIsError: Boolean);
  public
    constructor Create(const AOnResponse: TAIResponseCallback);
    destructor Destroy; override;
    procedure Detach;
    procedure Answer(const AMessage: string; const ARequestID: TGUID);
    procedure Error(const AMessage: string; const ARequestID: TGUID);
    procedure ModelsLoaded(const AModels: TArray<string>; const ARequestID: TGUID);
    procedure ImageLoaded(const AImage: TStream; const ARequestID: TGUID); overload;
    procedure ImageLoaded(const A64BitImages: TArray<string>; const ARequestID: TGUID); overload;
    procedure ImageURlLoaded(const AImageURls: TArray<string>; const ARequestID: TGUID);
    procedure SpeechLoaded(const ASpeech: TStream; const ARequestID: TGUID);
  end;

  { Lightweight, non-activating floating card to read long or multi-error lines cleanly }
  TTulipErrorPopover = class(TCustomForm)
  private
    FItems: TArray<TErrorItem>;
    FBgColor: TColor;
    FBorderColor: TColor;
    FTextColor: TColor;
    FLineNum: Integer;
    procedure WMMouseActivate(var Msg: TWMMouseActivate); message WM_MOUSEACTIVATE;
    function GetItemSeverityColor(const ASeverity: Integer): TColor;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure Paint; override;
  public
    constructor CreateNew(AOwner: TComponent; Dummy: Integer = 0); override;
    procedure ShowForLine(const ALineNum: Integer; const AAnchorScreenRect: TRect;
      const AItems: TArray<TErrorItem>; const AEditorBgColor: TColor);
    procedure HidePopover;
    property CurrentLine: Integer read FLineNum;
  end;

  TTulipErrorInline = class(TNotifierObject, INTACodeEditorEvents)
  private
    FErrors: TOTAErrors;
    FLastFile: string;
    FLastUpdate: UInt64;
    FLastErrorCheckTime: UInt64;
    FCodeLineWidth: Integer;
    FPaintErrorCount: Integer;
    FEditorServices: INTACodeEditorServices;
    FEditorBgColor: TColor;
    FLineCache: TDictionary<Integer, TErrorLineCache>;
    FVisibleHits: TDictionary<Integer, TPaintedErrorHit>;
    FAnimTimer: TTimer;
    FClock: TStopwatch;
    FLastEditorHandle: HWND;
    FHoveredLine: Integer;
    FHoveredButton: TInlineHoverButton;
    FHoverStartMs: Double;
    FFeedbackLine: Integer;
    FFeedbackStartMs: Double;
    FFeedbackDurationMs: Double;
    FFeedbackText: string;
    FFeedbackCanUndo: Boolean;
    FPopover: TTulipErrorPopover;
    FPopoverShownForLine: Integer;
    FHasActiveAI: Boolean;
    FActiveAIPlugin: IOTAAIPlugin;
    FAINotifierObj: TTulipAINotifier;
    FAINotifierIntf: IOTAAIServicesNotifier;
    FAINotifierIndex: Integer;
    FAIPendingLine: Integer;
    FAIPendingStartTick: UInt64;
    FAIPendingRequestID: TGUID;
    FIsDestroying: Boolean;
    FLastPulseInvalidateMs: Double;
    function GetSeverityColor(const ASeverity: Integer): TColor;
    function FindActiveAIPlugin: IOTAAIPlugin;
    procedure DetachAINotifier(const ACancelActive: Boolean = False);
    procedure HandleAIResponse(const AMessage: string; const ARequestID: TGUID; const AIsError: Boolean);
    procedure WriteToAIMessageView(const ATitle, ABody: string);
    procedure ShowAIResponseInPopover(const ALineNum: Integer; const ABody: string; const AIsError: Boolean);
    function FormatAllLineErrors(const AErrorData: TErrorLineCache): string;
    function BuildKaiPrompt(const ALineNum: Integer; const AErrorData: TErrorLineCache): string;
    procedure FindHit(const X, Y: Integer; out ALineNum: Integer; out AButton: TInlineHoverButton);
    procedure ExecuteClickAction(const AAction: TErrorClickAction; const ALineNum: Integer;
        const AErrorData: TErrorLineCache);
    procedure ExecuteQuickFix(const ALineNum: Integer; const AErrorData: TErrorLineCache);
    procedure ExecuteQuickFixUndo(const ALineNum: Integer);
    function ConfirmQuickFixWithDialog(const ALineNum: Integer; const APlan: TQuickFixPlan): Boolean;
    function NowMs: Double; inline;
    procedure InvalidateLine(const ALineNum: Integer; const AUpdateNow: Boolean = False);
    procedure InvalidateEditor;
    procedure HidePopoverSafe;
    procedure TryShowPopoverForHoveredLine;
    procedure OnAnimTimer(Sender: TObject);
    procedure EnsureAnimTimerRunning;
    procedure UpdateErrors(const Buffer: IOTAEditBuffer);
    procedure DrawInlineErrorNew(const Rect: TRect; const Context: INTACodeEditorPaintContext);

    procedure EditorScrolled(const Editor: TWinControl; const Direction: TCodeEditorScrollDirection);
    procedure EditorResized(const Editor: TWinControl);
    procedure EditorElided(const Editor: TWinControl; const LogicalLineNum: Integer);
    procedure EditorUnElided(const Editor: TWinControl; const LogicalLineNum: Integer);
    procedure EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure EditorMouseMove(const Editor: TWinControl; Shift: TShiftState; X, Y: Integer);
    procedure EditorMouseUp(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure BeginPaint(const Editor: TWinControl; const ForceFullRepaint: Boolean);
    procedure EndPaint(const Editor: TWinControl);
    procedure PaintGutter(const Rect: TRect; const Stage: TPaintGutterStage; const BeforeEvent: Boolean;
        var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
        var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    procedure PaintText(const Rect: TRect; const ColNum: SmallInt; const Text: string; const SyntaxCode: TOTASyntaxCode;
        const Hilight, BeforeEvent: Boolean; var AllowDefaultPainting: Boolean;
        const Context: INTACodeEditorPaintContext);

    function AllowedEvents: TCodeEditorEvents;
    function AllowedGutterStages: TPaintGutterStages;
    function AllowedLineStages: TPaintLineStages;
    function UIOptions: TCodeEditorUIOptions;
  public
    constructor Create;
    destructor Destroy; override;
  end;

procedure LoadSettings;
procedure Register;
procedure Unregister;

var
  EventNotifierIndex: Integer = -1;
  GNotifier: INTACodeEditorEvents;

implementation

uses
  Vcl.Clipbrd,
  Winapi.ShellAPI,
  System.NetEncoding,
  TulipErrorInline.consts;

const
  FADE_DURATION_MS     = 220.0; // Silky-smooth fade + slide duration
  MORPH_DURATION_MS    = 200.0; // Smooth color transition when severity changes
  HOVER_FADE_MS        = 130.0; // Crisp fade-in for hover quick action buttons
  POPOVER_DELAY_MS     = 320.0; // Gentle hover delay before showing full-message popover
  FEEDBACK_DURATION_MS = 900.0; // Brief confirmation pulse (Copied / AI Ready)
  UNDO_FEEDBACK_MS     = 4500.0; // Extended window for Quick Fix Undo button
  FEEDBACK_FADE_MS     = 260.0; // Smooth fade back to normal color
  AI_TIMEOUT_MS        = 30000; // 30s safety timeout so 'Asking AI...' can never hang forever
  TOKEN_PULSE_CYCLE_MS = 260.0; // Single pulse cycle duration
  TOKEN_PULSE_CYCLES   = 4;     // Pulse four times on hover, then return to normal
  TOKEN_PULSE_TOTAL_MS = TOKEN_PULSE_CYCLE_MS * TOKEN_PULSE_CYCLES;
  SLIDE_OFFSET_PX      = 10.0;  // Subtle horizontal slide paired with OutCubic fade-in
  FEEDBACK_GREEN_COLOR = $005B9E2E; // Soft emerald green (BGR)

  BTN_FIX_W         = 28;
  BTN_UNDO_W        = 38;
  BTN_COPY_W        = 34;
  BTN_AI_W          = 24;
  BTN_SEARCH_W      = 32;
  BTN_GAP           = 3;
  BTN_STRIP_AI_W    = 8 + BTN_COPY_W + BTN_GAP + BTN_AI_W + BTN_GAP + BTN_SEARCH_W + 4;
  BTN_STRIP_NO_AI_W = 8 + BTN_COPY_W + BTN_GAP + BTN_SEARCH_W + 4;

function SanitizeErrorText(const AText: string): string;
begin
  Result := AText.Replace(#13#10, ' ').Replace(#10, ' ').Replace(#13, ' ').Trim;
end;

function SeverityColorOf(const ASeverity: Integer): TColor;
begin
  case ASeverity of
    1:    Result := ErrorInfo.Color;
    2:    Result := WarningInfo.Color;
    3, 4: Result := HintInfo.Color;
  else
    Result := clGrayText;
  end;
end;

{ TTulipAINotifier }

constructor TTulipAINotifier.Create(const AOnResponse: TAIResponseCallback);
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FDetached := 0;
  FOnResponse := AOnResponse;
end;

destructor TTulipAINotifier.Destroy;
begin
  Detach;
  FreeAndNil(FLock);
  inherited Destroy;
end;

procedure TTulipAINotifier.Detach;
begin
  TInterlocked.Exchange(FDetached, 1);
  if Assigned(FLock) then
  begin
    FLock.Acquire;
    try
      FOnResponse := nil;
    finally
      FLock.Release;
    end;
  end
  else
    FOnResponse := nil;
end;

procedure TTulipAINotifier.DispatchResponse(const AMessage: string; const ARequestID: TGUID; const AIsError: Boolean);
var
  SelfRef: IOTAAIServicesNotifier;
begin
  if TInterlocked.CompareExchange(FDetached, 0, 0) <> 0 then
    Exit;

  // Keep notifier alive until the queued main-thread closure finishes checking FDetached
  SelfRef := Self;
  TThread.Queue(nil,
    procedure
    var
      Callback: TAIResponseCallback;
    begin
      try
        if TInterlocked.CompareExchange(FDetached, 0, 0) <> 0 then
          Exit;
        if Assigned(FLock) then
        begin
          FLock.Acquire;
          try
            Callback := FOnResponse;
          finally
            FLock.Release;
          end;
        end
        else
          Callback := FOnResponse;

        if Assigned(Callback) then
          Callback(AMessage, ARequestID, AIsError);
      finally
        SelfRef := nil;
      end;
    end);
end;

procedure TTulipAINotifier.Answer(const AMessage: string; const ARequestID: TGUID);
begin
  DispatchResponse(AMessage, ARequestID, False);
end;

procedure TTulipAINotifier.Error(const AMessage: string; const ARequestID: TGUID);
begin
  DispatchResponse(AMessage, ARequestID, True);
end;

procedure TTulipAINotifier.ModelsLoaded(const AModels: TArray<string>; const ARequestID: TGUID);
begin
end;

procedure TTulipAINotifier.ImageLoaded(const AImage: TStream; const ARequestID: TGUID);
begin
end;

procedure TTulipAINotifier.ImageLoaded(const A64BitImages: TArray<string>; const ARequestID: TGUID);
begin
end;

procedure TTulipAINotifier.ImageURlLoaded(const AImageURls: TArray<string>; const ARequestID: TGUID);
begin
end;

procedure TTulipAINotifier.SpeechLoaded(const ASpeech: TStream; const ARequestID: TGUID);
begin
end;

{ TTulipErrorPopover }

constructor TTulipErrorPopover.CreateNew(AOwner: TComponent; Dummy: Integer);
begin
  inherited CreateNew(AOwner, Dummy);
  BorderStyle := bsNone;
  FormStyle := fsStayOnTop;
  DoubleBuffered := True;
  AlphaBlend := True;
  AlphaBlendValue := 248;
  FLineNum := -1;
  Font.Name := 'Segoe UI';
  Font.Size := 9;
end;

procedure TTulipErrorPopover.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  Params.Style := WS_POPUP;
  Params.ExStyle := WS_EX_TOOLWINDOW or WS_EX_TOPMOST or WS_EX_NOACTIVATE;
end;

procedure TTulipErrorPopover.WMMouseActivate(var Msg: TWMMouseActivate);
begin
  Msg.Result := MA_NOACTIVATE;
end;

function TTulipErrorPopover.GetItemSeverityColor(const ASeverity: Integer): TColor;
begin
  Result := SeverityColorOf(ASeverity);
end;

procedure TTulipErrorPopover.ShowForLine(const ALineNum: Integer; const AAnchorScreenRect: TRect;
  const AItems: TArray<TErrorItem>; const AEditorBgColor: TColor);
const
  MAX_POPOVER_W = 480;
  MIN_POPOVER_W = 240;
  MAX_POPOVER_H = 300;
  PAD_X         = 12;
  PAD_Y         = 8;
  DOT_AREA_W    = 14;
  ROW_GAP       = 6;
var
  H, S, L: Word;
  IsDark: Boolean;
  PrimaryColor: TColor;
  CalcRect: TRect;
  I, TotalH, MaxRowW, PopW, PopH, X, Y: Integer;
  Mon: TMonitor;
  WorkArea: TRect;
begin
  if Length(AItems) = 0 then
  begin
    HidePopover;
    Exit;
  end;

  FLineNum := ALineNum;
  FItems := Copy(AItems);

  ColorRGBToHLS(ColorToRGB(AEditorBgColor), H, L, S);
  IsDark := L < 128;

  PrimaryColor := GetItemSeverityColor(FItems[0].Severity);
  if IsDark then
  begin
    FBgColor := TFluentColorHelper.Lerp(AEditorBgColor, clWhite, 0.08);
    FTextColor := $00EAEAEA;
  end
  else
  begin
    FBgColor := TFluentColorHelper.Lerp(AEditorBgColor, clBlack, 0.03);
    FTextColor := $00202020;
  end;
  FBorderColor := TFluentColorHelper.Lerp(FBgColor, PrimaryColor, 0.55);
  FTextColor := EnsureReadableContrast(FTextColor, FBgColor, 4.5);

  Canvas.Font.Assign(Font);
  TotalH := PAD_Y;
  MaxRowW := MIN_POPOVER_W - (PAD_X * 2) - DOT_AREA_W;

  for I := Low(FItems) to High(FItems) do
  begin
    CalcRect := TRect.Create(0, 0, MAX_POPOVER_W - (PAD_X * 2) - DOT_AREA_W, 0);
    Winapi.Windows.DrawText(Canvas.Handle, PChar(FItems[I].Text), -1, CalcRect,
      DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    MaxRowW := Max(MaxRowW, CalcRect.Width);
    Inc(TotalH, Max(18, CalcRect.Height));
    if I < High(FItems) then
      Inc(TotalH, ROW_GAP);
  end;
  Inc(TotalH, PAD_Y);

  PopW := EnsureRange(MaxRowW + (PAD_X * 2) + DOT_AREA_W + 4, MIN_POPOVER_W, MAX_POPOVER_W);
  PopH := EnsureRange(TotalH, 34, MAX_POPOVER_H);

  // Position cleanly below the error pill, clamped to monitor work area
  Mon := Screen.MonitorFromPoint(Point(AAnchorScreenRect.Left, AAnchorScreenRect.Bottom));
  if Assigned(Mon) then
    WorkArea := Mon.WorkareaRect
  else
    WorkArea := Screen.WorkAreaRect;

  X := AAnchorScreenRect.Left;
  if X + PopW > WorkArea.Right - 8 then
    X := WorkArea.Right - PopW - 8;
  if X < WorkArea.Left + 8 then
    X := WorkArea.Left + 8;

  Y := AAnchorScreenRect.Bottom + 4;
  if Y + PopH > WorkArea.Bottom - 8 then
    Y := AAnchorScreenRect.Top - PopH - 4;
  if Y < WorkArea.Top + 8 then
    Y := WorkArea.Top + 8;

  SetBounds(X, Y, PopW, PopH);
  ShowWindow(Handle, SW_SHOWNOACTIVATE);
  Invalidate;
end;

procedure TTulipErrorPopover.HidePopover;
begin
  FLineNum := -1;
  if HandleAllocated and IsWindowVisible(Handle) then
    ShowWindow(Handle, SW_HIDE);
end;

procedure TTulipErrorPopover.Paint;
const
  PAD_X      = 12;
  PAD_Y      = 8;
  DOT_SIZE   = 6;
  DOT_AREA_W = 14;
  ROW_GAP    = 6;
var
  R, TextRect, DotRect: TRect;
  I, CurY, RowH: Integer;
  SevColor, SepColor: TColor;
begin
  R := ClientRect;
  Canvas.Brush.Color := FBgColor;
  Canvas.Brush.Style := bsSolid;
  Canvas.Pen.Color := FBorderColor;
  Canvas.Pen.Width := 1;
  Canvas.Rectangle(R);

  // Subtle top accent strip
  if Length(FItems) > 0 then
  begin
    Canvas.Brush.Color := GetItemSeverityColor(FItems[0].Severity);
    Canvas.FillRect(TRect.Create(1, 1, R.Right - 1, 3));
  end;

  Canvas.Font.Assign(Font);
  SepColor := TFluentColorHelper.Lerp(FBgColor, FBorderColor, 0.35);
  CurY := PAD_Y + 1;

  for I := Low(FItems) to High(FItems) do
  begin
    if CurY >= R.Bottom - PAD_Y then
      Break;

    SevColor := GetItemSeverityColor(FItems[I].Severity);

    // Measure wrapped height for this item
    TextRect := TRect.Create(PAD_X + DOT_AREA_W, CurY, R.Right - PAD_X, R.Bottom - PAD_Y);
    RowH := Winapi.Windows.DrawText(Canvas.Handle, PChar(FItems[I].Text), -1, TextRect,
      DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    RowH := Max(18, RowH);

    // Draw severity dot aligned with first line
    DotRect := TRect.Create(
      PAD_X,
      CurY + 5,
      PAD_X + DOT_SIZE,
      CurY + 5 + DOT_SIZE
    );
    Canvas.Brush.Color := SevColor;
    Canvas.Pen.Color := SevColor;
    Canvas.Ellipse(DotRect);

    // Draw wrapped full text
    TextRect := TRect.Create(PAD_X + DOT_AREA_W, CurY, R.Right - PAD_X, Min(CurY + RowH + 2, R.Bottom - PAD_Y));
    Canvas.Font.Color := FTextColor;
    Canvas.Brush.Style := bsClear;
    Winapi.Windows.DrawText(Canvas.Handle, PChar(FItems[I].Text), -1, TextRect,
      DT_WORDBREAK or DT_NOPREFIX or DT_END_ELLIPSIS);

    Inc(CurY, RowH);
    if (I < High(FItems)) and (CurY + ROW_GAP < R.Bottom - PAD_Y) then
    begin
      Canvas.Pen.Color := SepColor;
      Canvas.MoveTo(PAD_X, CurY + (ROW_GAP div 2));
      Canvas.LineTo(R.Right - PAD_X, CurY + (ROW_GAP div 2));
      Inc(CurY, ROW_GAP);
    end;
  end;
end;

{ TTulipErrorInline }

function TTulipErrorInline.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintTextEvents, cevPaintLineEvents, cevMouseEvents];
end;

function TTulipErrorInline.AllowedGutterStages: TPaintGutterStages;
begin
  Result := [];
end;

function TTulipErrorInline.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsBackground, plsEndPaint];
end;

procedure TTulipErrorInline.BeginPaint(const Editor: TWinControl; const ForceFullRepaint: Boolean);
begin
  FCodeLineWidth := 0;
  if ForceFullRepaint and Assigned(FVisibleHits) then
    FVisibleHits.Clear;
end;

constructor TTulipErrorInline.Create;
begin
  inherited Create;
  LoadSettings;
  FLineCache := TDictionary<Integer, TErrorLineCache>.Create;
  FVisibleHits := TDictionary<Integer, TPaintedErrorHit>.Create;
  FClock := TStopwatch.StartNew;
  FLastEditorHandle := 0;
  FHoveredLine := -1;
  FHoveredButton := hbNone;
  FHoverStartMs := 0;
  FFeedbackLine := -1;
  FFeedbackStartMs := 0;
  FFeedbackDurationMs := FEEDBACK_DURATION_MS;
  FFeedbackText := '';
  FFeedbackCanUndo := False;
  FPopover := nil;
  FPopoverShownForLine := -1;
  FHasActiveAI := False;
  FActiveAIPlugin := nil;
  FAINotifierObj := nil;
  FAINotifierIntf := nil;
  FAINotifierIndex := -1;
  FAIPendingLine := -1;
  FAIPendingStartTick := 0;
  FAIPendingRequestID := TGUID.Empty;
  FIsDestroying := False;

  FAnimTimer := TTimer.Create(nil);
  FAnimTimer.Enabled := False;
  FAnimTimer.Interval := 10; // High-cadence timer; dirty-rect invalidation keeps cost tiny
  FAnimTimer.OnTimer := OnAnimTimer;

  FHasActiveAI := FindActiveAIPlugin <> nil;

  FEditorBgColor := clWhite;
  try
    if Supports(BorlandIDEServices, INTACodeEditorServices, FEditorServices) and
       Assigned(FEditorServices.Options) then
      FEditorBgColor := FEditorServices.Options.BackgroundColor[atWhiteSpace];
  except
    FEditorBgColor := clWhite;
  end;
end;

destructor TTulipErrorInline.Destroy;
begin
  FIsDestroying := True;
  DetachAINotifier(True);
  if Assigned(FAnimTimer) then
  begin
    FAnimTimer.Enabled := False;
    FreeAndNil(FAnimTimer);
  end;
  FreeAndNil(FPopover);
  FLastEditorHandle := 0;
  FEditorServices := nil;
  FreeAndNil(FVisibleHits);
  FreeAndNil(FLineCache);
  inherited Destroy;
end;

function TTulipErrorInline.FindActiveAIPlugin: IOTAAIPlugin;
var
  I: Integer;
  Plugin: IOTAAIPlugin;
begin
  Result := nil;
  try
    if not Assigned(AIEngineService) then
      Exit;

    for I := 0 to AIEngineService.PluginCount - 1 do
    begin
      Plugin := AIEngineService.GetPluginByIndex(I);
      if Assigned(Plugin) and Plugin.Enabled and (afChat in Plugin.AvailableFeatures) then
        Exit(Plugin);
    end;
  except
    Result := nil;
  end;
end;

procedure TTulipErrorInline.DetachAINotifier(const ACancelActive: Boolean);
begin
  try
    if Assigned(FAINotifierObj) then
      FAINotifierObj.Detach;
    if ACancelActive and Assigned(FActiveAIPlugin) and (FAIPendingLine >= 0) then
      FActiveAIPlugin.Cancel;
    if Assigned(FActiveAIPlugin) and (FAINotifierIndex >= 0) then
      FActiveAIPlugin.RemoveNotifier(FAINotifierIndex);
  except
  end;
  FAINotifierIndex := -1;
  FAINotifierObj := nil;
  FAINotifierIntf := nil;
  FActiveAIPlugin := nil;
  FAIPendingLine := -1;
  FAIPendingStartTick := 0;
  FAIPendingRequestID := TGUID.Empty;
end;

procedure TTulipErrorInline.WriteToAIMessageView(const ATitle, ABody: string);
var
  MsgServices: IOTAMessageServices;
  Group: IOTAMessageGroup;
  Lines: TStringList;
  I: Integer;
begin
  try
    if not Supports(BorlandIDEServices, IOTAMessageServices, MsgServices) then
      Exit;

    Group := MsgServices.GetGroup('Tulip AI');
    if Group = nil then
      Group := MsgServices.AddMessageGroup('Tulip AI');

    MsgServices.ClearMessageGroup(Group);
    MsgServices.AddTitleMessage(ATitle, Group);

    Lines := TStringList.Create;
    try
      Lines.Text := ABody.Trim;
      for I := 0 to Lines.Count - 1 do
        MsgServices.AddTitleMessage('  ' + Lines[I], Group);
    finally
      Lines.Free;
    end;

    MsgServices.ShowMessageView(Group);
  except
  end;
end;

procedure TTulipErrorInline.ShowAIResponseInPopover(const ALineNum: Integer; const ABody: string; const AIsError: Boolean);
var
  HitInfo: TPaintedErrorHit;
  TopLeftPt, BotRightPt, CursorPt: TPoint;
  ScreenRect: TRect;
  AIItems: TArray<TErrorItem>;
begin
  if (ALineNum < 0) or (FLastEditorHandle = 0) or not Winapi.Windows.IsWindow(FLastEditorHandle) then
    Exit;

  if Assigned(FVisibleHits) and FVisibleHits.TryGetValue(ALineNum, HitInfo) then
  begin
    TopLeftPt := HitInfo.PillRect.TopLeft;
    BotRightPt := HitInfo.PillRect.BottomRight;
    Winapi.Windows.ClientToScreen(FLastEditorHandle, TopLeftPt);
    Winapi.Windows.ClientToScreen(FLastEditorHandle, BotRightPt);
    ScreenRect := TRect.Create(TopLeftPt, BotRightPt);
  end
  else if Winapi.Windows.GetCursorPos(CursorPt) then
    ScreenRect := TRect.Create(CursorPt.X, CursorPt.Y, CursorPt.X + 200, CursorPt.Y + 20)
  else
  begin
    WriteToAIMessageView(Format('Tulip AI (Line %d):', [ALineNum]), ABody);
    Exit;
  end;

  SetLength(AIItems, 1);
  if AIsError then
  begin
    AIItems[0].Text := 'AI Error: ' + ABody.Trim;
    AIItems[0].Severity := 1;
  end
  else
  begin
    AIItems[0].Text := ABody.Trim;
    AIItems[0].Severity := 3;
  end;
  AIItems[0].StartCol := 1;

  if not Assigned(FPopover) then
    FPopover := TTulipErrorPopover.CreateNew(nil);

  FPopover.ShowForLine(ALineNum, ScreenRect, AIItems, FEditorBgColor);
  FPopoverShownForLine := ALineNum;
end;

procedure TTulipErrorInline.HandleAIResponse(const AMessage: string; const ARequestID: TGUID; const AIsError: Boolean);
var
  LineForFeedback: Integer;
begin
  if FIsDestroying then
    Exit;

  if (FAIPendingRequestID <> TGUID.Empty) and (ARequestID <> TGUID.Empty) and
     (ARequestID <> FAIPendingRequestID) then
    Exit;

  LineForFeedback := FAIPendingLine;
  DetachAINotifier;

  if AIOutputTarget in [aoBoth, aoMessagesOnly] then
  begin
    if AIsError then
      WriteToAIMessageView(Format('Tulip AI Error (Line %d):', [LineForFeedback]), AMessage)
    else
      WriteToAIMessageView(Format('Tulip AI Suggestion (%s, Line %d):', [ExtractFileName(FLastFile), LineForFeedback]), AMessage);
  end;

  if AIOutputTarget in [aoBoth, aoPopoverOnly] then
    ShowAIResponseInPopover(LineForFeedback, AMessage, AIsError);

  if LineForFeedback >= 0 then
  begin
    FFeedbackLine := LineForFeedback;
    FFeedbackStartMs := NowMs;
    FFeedbackDurationMs := FEEDBACK_DURATION_MS;
    FFeedbackCanUndo := False;
    if AIsError then
      FFeedbackText := 'AI Error'
    else
      FFeedbackText := #$2713' AI Ready';
    EnsureAnimTimerRunning;
    InvalidateLine(LineForFeedback, True);
  end;
end;

function TTulipErrorInline.GetSeverityColor(const ASeverity: Integer): TColor;
begin
  Result := SeverityColorOf(ASeverity);
end;

function TTulipErrorInline.FormatAllLineErrors(const AErrorData: TErrorLineCache): string;
var
  SB: TStringBuilder;
  I: Integer;
begin
  if Length(AErrorData.Items) <= 1 then
    Exit(AErrorData.Text);

  SB := TStringBuilder.Create;
  try
    for I := Low(AErrorData.Items) to High(AErrorData.Items) do
    begin
      if I > Low(AErrorData.Items) then
        SB.AppendLine;
      SB.AppendFormat('%d) %s', [I + 1, AErrorData.Items[I].Text]);
    end;
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

function TTulipErrorInline.BuildKaiPrompt(const ALineNum: Integer; const AErrorData: TErrorLineCache): string;
const
  CONTEXT_RADIUS = 5;
  MAX_READ_BYTES = 2 * 1024 * 1024; // 2MB safety cap
  CHUNK_SIZE     = 32768;
var
  EdServices: IOTAEditorServices;
  TopBuf: IOTAEditBuffer;
  Reader: IOTAEditReader;
  Mem: TBytesStream;
  Chunk: TBytes;
  BytesRead, Offset: Integer;
  SourceText: string;
  Lines: TStringList;
  StartIdx, EndIdx, I: Integer;
  SB: TStringBuilder;
  FileNameDisplay, Prefix: string;
begin
  FileNameDisplay := FLastFile;
  if FileNameDisplay.IsEmpty then
    FileNameDisplay := 'CurrentUnit.pas';

  SB := TStringBuilder.Create;
  try
    if Length(AErrorData.Items) > 1 then
    begin
      SB.AppendFormat('Fix these %d Delphi compiler issues in `%s` (Line %d):',
        [Length(AErrorData.Items), FileNameDisplay, ALineNum]).AppendLine;
      for I := Low(AErrorData.Items) to High(AErrorData.Items) do
        SB.AppendFormat('- [Col %d] %s', [Max(1, AErrorData.Items[I].StartCol), AErrorData.Items[I].Text]).AppendLine;
    end
    else
    begin
      SB.AppendFormat('Fix this Delphi compiler error in `%s` (Line %d, Col %d):',
        [FileNameDisplay, ALineNum, Max(1, AErrorData.StartCol)]).AppendLine;
      SB.Append('Error: ').AppendLine(AErrorData.Text);
    end;

    // Attempt to read +-5 surrounding lines from the live IDE buffer
    try
      if Supports(BorlandIDEServices, IOTAEditorServices, EdServices) then
      begin
        TopBuf := EdServices.TopBuffer;
        if Assigned(TopBuf) and (FLastFile.IsEmpty or SameText(TopBuf.FileName, FLastFile)) then
        begin
          Reader := TopBuf.CreateReader;
          if Assigned(Reader) then
          begin
            Mem := TBytesStream.Create;
            try
              SetLength(Chunk, CHUNK_SIZE);
              Offset := 0;
              while Offset < MAX_READ_BYTES do
              begin
                BytesRead := Reader.GetText(Offset, PAnsiChar(@Chunk[0]), CHUNK_SIZE);
                if BytesRead <= 0 then
                  Break;
                Mem.WriteBuffer(Chunk[0], BytesRead);
                Inc(Offset, BytesRead);
                if BytesRead < CHUNK_SIZE then
                  Break;
              end;

              if Mem.Size > 0 then
              begin
                var DetectedEnc: TEncoding := nil;
                var PreambleLen := TEncoding.GetBufferEncoding(Mem.Bytes, DetectedEnc, TEncoding.UTF8);
                try
                  SourceText := DetectedEnc.GetString(Mem.Bytes, PreambleLen, Mem.Size - PreambleLen);
                except
                  SourceText := TEncoding.Default.GetString(Mem.Bytes, 0, Mem.Size);
                end;
                Lines := TStringList.Create;
                try
                  Lines.Text := SourceText;
                  if Lines.Count > 0 then
                  begin
                    StartIdx := Max(0, (ALineNum - 1) - CONTEXT_RADIUS);
                    EndIdx := Min(Lines.Count - 1, (ALineNum - 1) + CONTEXT_RADIUS);
                    SB.AppendLine;
                    SB.AppendFormat('Code context (Lines %d-%d):', [StartIdx + 1, EndIdx + 1]).AppendLine;
                    for I := StartIdx to EndIdx do
                    begin
                      if (I + 1) = ALineNum then
                        Prefix := '> '
                      else
                        Prefix := '  ';
                      SB.AppendFormat('%s%4d: %s', [Prefix, I + 1, Lines[I]]).AppendLine;
                    end;
                  end;
                finally
                  Lines.Free;
                end;
              end;
            finally
              Mem.Free;
            end;
          end;
        end;
      end;
    except
      // If buffer read fails, still return the clean error prompt without context
    end;

    Result := SB.ToString.TrimRight;
  finally
    SB.Free;
  end;
end;

procedure TTulipErrorInline.FindHit(const X, Y: Integer; out ALineNum: Integer; out AButton: TInlineHoverButton);
var
  Pair: TPair<Integer, TPaintedErrorHit>;
  Pt: TPoint;
begin
  ALineNum := -1;
  AButton := hbNone;
  if not Assigned(FVisibleHits) or (FVisibleHits.Count = 0) then
    Exit;

  Pt := Point(X, Y);
  for Pair in FVisibleHits do
  begin
    if Pair.Value.PillRect.Contains(Pt) then
    begin
      ALineNum := Pair.Key;
      if (Pair.Key = FFeedbackLine) and FFeedbackCanUndo and
         (not Pair.Value.UndoRect.IsEmpty) and Pair.Value.UndoRect.Contains(Pt) then
      begin
        AButton := hbUndo;
        Exit;
      end;
      if ShowHoverButtons then
      begin
        if (not Pair.Value.FixRect.IsEmpty) and Pair.Value.FixRect.Contains(Pt) then
        begin
          AButton := hbFix;
          Exit;
        end
        else if (not Pair.Value.CopyRect.IsEmpty) and Pair.Value.CopyRect.Contains(Pt) then
        begin
          AButton := hbCopy;
          Exit;
        end
        else if (not Pair.Value.AIRect.IsEmpty) and Pair.Value.AIRect.Contains(Pt) then
        begin
          AButton := hbAI;
          Exit;
        end
        else if (not Pair.Value.SearchRect.IsEmpty) and Pair.Value.SearchRect.Contains(Pt) then
        begin
          AButton := hbSearch;
          Exit;
        end;
      end;
      AButton := hbBody;
      Exit;
    end;
  end;
end;

function TTulipErrorInline.NowMs: Double;
begin
  Result := FClock.Elapsed.TotalMilliseconds;
end;

procedure TTulipErrorInline.InvalidateLine(const ALineNum: Integer; const AUpdateNow: Boolean);
var
  HitInfo: TPaintedErrorHit;
  DirtyRect: TRect;
begin
  if (FLastEditorHandle = 0) or not Winapi.Windows.IsWindow(FLastEditorHandle) then
    Exit;

  if (ALineNum >= 0) and Assigned(FVisibleHits) and FVisibleHits.TryGetValue(ALineNum, HitInfo) and
     (not HitInfo.LineRect.IsEmpty) then
  begin
    DirtyRect := HitInfo.LineRect;
    Winapi.Windows.InvalidateRect(FLastEditorHandle, @DirtyRect, False);
    if AUpdateNow then
      Winapi.Windows.UpdateWindow(FLastEditorHandle);
  end
  else
    InvalidateEditor;
end;

procedure TTulipErrorInline.InvalidateEditor;
begin
  if (FLastEditorHandle <> 0) and Winapi.Windows.IsWindow(FLastEditorHandle) then
    Winapi.Windows.InvalidateRect(FLastEditorHandle, nil, False);
end;

procedure TTulipErrorInline.HidePopoverSafe;
begin
  FPopoverShownForLine := -1;
  if Assigned(FPopover) then
    FPopover.HidePopover;
end;

procedure TTulipErrorInline.TryShowPopoverForHoveredLine;
var
  ErrorData: TErrorLineCache;
  HitInfo: TPaintedErrorHit;
  TopLeftPt, BotRightPt: TPoint;
  ScreenRect: TRect;
begin
  if (not ShowErrorPopover) or (FHoveredLine < 0) or (FHoveredLine = FFeedbackLine) or
     (FLastEditorHandle = 0) or not Winapi.Windows.IsWindow(FLastEditorHandle) then
    Exit;

  if not Assigned(FLineCache) or not FLineCache.TryGetValue(FHoveredLine, ErrorData) then
    Exit;
  if not Assigned(FVisibleHits) or not FVisibleHits.TryGetValue(FHoveredLine, HitInfo) then
    Exit;

  // If hovering specifically over the Fix button, show Quick Fix Diff preview
  if (FHoveredButton = hbFix) and EnableQuickFix then
  begin
    var Plan := BuildQuickFixPlan(FLastFile, FHoveredLine, ErrorData.Items);
    if Plan.Valid then
    begin
      var FixItems: TArray<TErrorItem>;
      SetLength(FixItems, 3);
      FixItems[0].Text := 'Quick Fix: ' + Plan.Title + ' (' + Plan.Reason + ')';
      FixItems[0].Severity := 3;
      FixItems[0].StartCol := 1;
      FixItems[1].Text := Format('Line %d  -  %s', [Plan.TargetLine, Plan.BeforeText.Trim]);
      FixItems[1].Severity := 1;
      FixItems[1].StartCol := 1;
      FixItems[2].Text := Format('Line %d  +  %s', [Plan.TargetLine, Plan.AfterText.Trim]);
      FixItems[2].Severity := 4;
      FixItems[2].StartCol := 1;

      TopLeftPt := HitInfo.PillRect.TopLeft;
      BotRightPt := HitInfo.PillRect.BottomRight;
      Winapi.Windows.ClientToScreen(FLastEditorHandle, TopLeftPt);
      Winapi.Windows.ClientToScreen(FLastEditorHandle, BotRightPt);
      ScreenRect := TRect.Create(TopLeftPt, BotRightPt);

      if not Assigned(FPopover) then
        FPopover := TTulipErrorPopover.CreateNew(nil);
      FPopover.ShowForLine(FHoveredLine, ScreenRect, FixItems, FEditorBgColor);
      FPopoverShownForLine := FHoveredLine;
      Exit;
    end;
  end;

  // Show popover only when text is truncated OR there are multiple errors on this line
  if (not HitInfo.IsTruncated) and (Length(ErrorData.Items) <= 1) then
    Exit;

  TopLeftPt := HitInfo.PillRect.TopLeft;
  BotRightPt := HitInfo.PillRect.BottomRight;
  Winapi.Windows.ClientToScreen(FLastEditorHandle, TopLeftPt);
  Winapi.Windows.ClientToScreen(FLastEditorHandle, BotRightPt);
  ScreenRect := TRect.Create(TopLeftPt, BotRightPt);

  if not Assigned(FPopover) then
    FPopover := TTulipErrorPopover.CreateNew(nil);

  FPopover.ShowForLine(FHoveredLine, ScreenRect, ErrorData.Items, FEditorBgColor);
  FPopoverShownForLine := FHoveredLine;
end;

procedure TTulipErrorInline.ExecuteClickAction(const AAction: TErrorClickAction;
  const ALineNum: Integer; const AErrorData: TErrorLineCache);
var
  EdServices: IOTAEditorServices;
  TopView: IOTAEditView;
  EditPos: TOTAEditPos;
  SearchUrl, QueryText: string;
  Plugin: IOTAAIPlugin;
  ReqID: TGUID;
  ShellRes: HINST;

  procedure ShowFeedback(const AText: string; const ACanUndo: Boolean = False;
    const ADurationMs: Double = FEEDBACK_DURATION_MS);
  begin
    FFeedbackLine := ALineNum;
    FFeedbackStartMs := NowMs;
    FFeedbackDurationMs := ADurationMs;
    FFeedbackCanUndo := ACanUndo;
    FFeedbackText := AText;
    EnsureAnimTimerRunning;
    InvalidateLine(ALineNum, True);
  end;

  function TryCopyToClipboard(const AText: string): Boolean;
  var
    Tries: Integer;
  begin
    Result := False;
    for Tries := 1 to 3 do
    begin
      try
        Clipboard.AsText := AText;
        Exit(True);
      except
        Sleep(20);
      end;
    end;
  end;

begin
  HidePopoverSafe;
  try
    case AAction of
      caCopy:
        begin
          if TryCopyToClipboard(FormatAllLineErrors(AErrorData)) then
          begin
            if Length(AErrorData.Items) > 1 then
              ShowFeedback(Format(#$2713' Copied (%d)', [Length(AErrorData.Items)]))
            else
              ShowFeedback(#$2713' Copied');
          end
          else
            ShowFeedback('Clipboard Busy');
        end;

      caAskIDEAI:
        begin
          // Guard against rapid double/triple clicks on the same line
          if FAIPendingLine = ALineNum then
            Exit;

          Plugin := FindActiveAIPlugin;
          if Assigned(Plugin) then
          begin
            DetachAINotifier(True);
            try
              FActiveAIPlugin := Plugin;
              FAINotifierObj := TTulipAINotifier.Create(HandleAIResponse);
              FAINotifierIntf := FAINotifierObj; // ARC-managed lifetime prevents leaks on failure
              FAINotifierIndex := Plugin.AddNotifier(FAINotifierIntf);
              if FAINotifierIndex < 0 then
              begin
                DetachAINotifier(False);
                ShowFeedback('AI Unavailable');
                Exit;
              end;

              FAIPendingLine := ALineNum;
              FAIPendingStartTick := GetTickCount64;
              FAIPendingRequestID := TGUID.Empty;

              ReqID := Plugin.Chat(BuildKaiPrompt(ALineNum, AErrorData));
              if ReqID = TGUID.Empty then
              begin
                // If response arrived synchronously, FAINotifierObj is already detached
                if Assigned(FAINotifierObj) then
                begin
                  DetachAINotifier(False);
                  ShowFeedback('AI Request Rejected');
                end;
                Exit;
              end;

              if Assigned(FAINotifierObj) then
              begin
                FAIPendingRequestID := ReqID;
                EnsureAnimTimerRunning;
                InvalidateLine(ALineNum, True);
              end;
            except
              DetachAINotifier(True);
              ShowFeedback('AI Request Failed');
            end;
          end
          else
          begin
            if TryCopyToClipboard(BuildKaiPrompt(ALineNum, AErrorData)) then
              ShowFeedback(#$2713' Prompt Copied')
            else
              ShowFeedback('Clipboard Busy');
          end;
        end;

      caJumpToColumn:
        begin
          if Supports(BorlandIDEServices, IOTAEditorServices, EdServices) then
          begin
            TopView := EdServices.TopView;
            if Assigned(TopView) then
            begin
              EditPos.Line := ALineNum;
              EditPos.Col := Max(1, AErrorData.StartCol);
              TopView.CursorPos := EditPos;
              TopView.Paint;
            end;
          end;
        end;

      caSearchOnline:
        begin
          QueryText := ('Delphi ' + AErrorData.Text).Substring(0, 400);
          SearchUrl := 'https://www.google.com/search?q=' +
            TNetEncoding.URL.Encode(QueryText);
          ShellRes := ShellExecute(0, 'open', PChar(SearchUrl), nil, nil, SW_SHOWNORMAL);
          if ShellRes <= 32 then
            ShowFeedback('Browser Launch Failed');
        end;

      caNone:
        ;
    end;
  except
    on E: Exception do
      OutputDebugString(PChar('TulipErrorInline.ExecuteClickAction: ' + E.Message));
  end;
end;

function TTulipErrorInline.ConfirmQuickFixWithDialog(const ALineNum: Integer; const APlan: TQuickFixPlan): Boolean;
var
  Dlg: TForm;
  LblTitle, LblReason, LblLine: TLabel;
  MemoDiff: TMemo;
  BtnApply, BtnCancel: TButton;
  HitInfo: TPaintedErrorHit;
  Pt: TPoint;
begin
  Dlg := TForm.CreateNew(nil);
  try
    Dlg.Caption := 'Tulip Quick Fix Preview';
    Dlg.BorderStyle := bsDialog;
    Dlg.Width := 520;
    Dlg.Height := 270;
    Dlg.Font.Name := 'Segoe UI';
    Dlg.Font.Size := 9;

    if (FLastEditorHandle <> 0) and Winapi.Windows.IsWindow(FLastEditorHandle) and
       Assigned(FVisibleHits) and FVisibleHits.TryGetValue(ALineNum, HitInfo) then
    begin
      Pt := Point(HitInfo.PillRect.Left, HitInfo.PillRect.Bottom + 6);
      Winapi.Windows.ClientToScreen(FLastEditorHandle, Pt);
      Dlg.Position := poDesigned;
      Dlg.Left := EnsureRange(Pt.X, Screen.WorkAreaRect.Left + 12, Screen.WorkAreaRect.Right - Dlg.Width - 12);
      Dlg.Top := EnsureRange(Pt.Y, Screen.WorkAreaRect.Top + 12, Screen.WorkAreaRect.Bottom - Dlg.Height - 12);
    end
    else
      Dlg.Position := poScreenCenter;

    LblTitle := TLabel.Create(Dlg);
    LblTitle.Parent := Dlg;
    LblTitle.Left := 14;
    LblTitle.Top := 12;
    LblTitle.Font.Style := [fsBold];
    LblTitle.Font.Size := 10;
    LblTitle.Caption := APlan.Title;

    LblReason := TLabel.Create(Dlg);
    LblReason.Parent := Dlg;
    LblReason.Left := 14;
    LblReason.Top := 34;
    LblReason.Caption := APlan.Reason;

    LblLine := TLabel.Create(Dlg);
    LblLine.Parent := Dlg;
    LblLine.Left := 14;
    LblLine.Top := 54;
    LblLine.Font.Color := clGrayText;
    LblLine.Caption := Format('Target: %s (Line %d)', [ExtractFileName(APlan.FileName), APlan.TargetLine]);

    MemoDiff := TMemo.Create(Dlg);
    MemoDiff.Parent := Dlg;
    MemoDiff.Left := 14;
    MemoDiff.Top := 76;
    MemoDiff.Width := Dlg.ClientWidth - 28;
    MemoDiff.Height := 112;
    MemoDiff.ReadOnly := True;
    MemoDiff.ScrollBars := ssBoth;
    MemoDiff.WordWrap := False;
    MemoDiff.Font.Name := 'Consolas';
    MemoDiff.Font.Size := 9;
    MemoDiff.Lines.Add('--- BEFORE ---');
    MemoDiff.Lines.Add(APlan.BeforeText);
    MemoDiff.Lines.Add('+++ AFTER +++');
    MemoDiff.Lines.Add(APlan.AfterText);

    BtnApply := TButton.Create(Dlg);
    BtnApply.Parent := Dlg;
    BtnApply.Caption := 'Apply Fix';
    BtnApply.ModalResult := mrOk;
    BtnApply.Default := True;
    BtnApply.Width := 96;
    BtnApply.Height := 28;
    BtnApply.Left := Dlg.ClientWidth - 208;
    BtnApply.Top := Dlg.ClientHeight - 40;

    BtnCancel := TButton.Create(Dlg);
    BtnCancel.Parent := Dlg;
    BtnCancel.Caption := 'Cancel';
    BtnCancel.ModalResult := mrCancel;
    BtnCancel.Cancel := True;
    BtnCancel.Width := 90;
    BtnCancel.Height := 28;
    BtnCancel.Left := Dlg.ClientWidth - 104;
    BtnCancel.Top := Dlg.ClientHeight - 40;

    Result := Dlg.ShowModal = mrOk;
  finally
    Dlg.Free;
  end;
end;

procedure TTulipErrorInline.ExecuteQuickFix(const ALineNum: Integer; const AErrorData: TErrorLineCache);
var
  Plan: TQuickFixPlan;
  ErrMsg: string;

  procedure SetFixFeedback(const AText: string; const ACanUndo: Boolean; const ADurationMs: Double);
  begin
    FFeedbackLine := ALineNum;
    FFeedbackStartMs := NowMs;
    FFeedbackDurationMs := ADurationMs;
    FFeedbackCanUndo := ACanUndo;
    FFeedbackText := AText;
    EnsureAnimTimerRunning;
    InvalidateLine(ALineNum, True);
  end;

begin
  HidePopoverSafe;
  if not EnableQuickFix then
    Exit;

  Plan := BuildQuickFixPlan(FLastFile, ALineNum, AErrorData.Items);
  if not Plan.Valid then
  begin
    SetFixFeedback('No Quick Fix', False, FEEDBACK_DURATION_MS);
    Exit;
  end;

  if QuickFixConfirmBeforeApply and (not ConfirmQuickFixWithDialog(ALineNum, Plan)) then
    Exit;

  if ApplyQuickFixPlan(Plan, ErrMsg) then
  begin
    FLastUpdate := 0;
    SetFixFeedback(#$2713' Fixed', True, UNDO_FEEDBACK_MS);
    InvalidateEditor;
  end
  else
    SetFixFeedback('Fix Failed', False, FEEDBACK_DURATION_MS);
end;

procedure TTulipErrorInline.ExecuteQuickFixUndo(const ALineNum: Integer);
var
  ErrMsg: string;
begin
  HidePopoverSafe;
  if UndoLastQuickFix(FLastFile, ErrMsg) then
  begin
    FLastUpdate := 0;
    FFeedbackLine := ALineNum;
    FFeedbackStartMs := NowMs;
    FFeedbackDurationMs := FEEDBACK_DURATION_MS;
    FFeedbackCanUndo := False;
    FFeedbackText := #$21B6' Undone';
    EnsureAnimTimerRunning;
    InvalidateEditor;
  end
  else
  begin
    FFeedbackLine := ALineNum;
    FFeedbackStartMs := NowMs;
    FFeedbackDurationMs := FEEDBACK_DURATION_MS;
    FFeedbackCanUndo := False;
    FFeedbackText := 'Use Ctrl+Z';
    EnsureAnimTimerRunning;
    InvalidateLine(ALineNum, True);
  end;
end;

procedure TTulipErrorInline.EnsureAnimTimerRunning;
begin
  if Assigned(FAnimTimer) and not FAnimTimer.Enabled then
    FAnimTimer.Enabled := True;
end;

procedure TTulipErrorInline.OnAnimTimer(Sender: TObject);
var
  NowTick: UInt64;
  CurMs: Double;
  HasActiveAnim: Boolean;
  NeedsFlush: Boolean;
  Pair: TPair<Integer, TErrorLineCache>;
  CursorPt: TPoint;
  HitLine, OldHovered: Integer;
  HitBtn: TInlineHoverButton;
  TimedOutLine: Integer;

  procedure MarkLineDirty(const ALine: Integer);
  begin
    if ALine >= 0 then
    begin
      InvalidateLine(ALine, False);
      NeedsFlush := True;
    end;
  end;

begin
  try
    NowTick := GetTickCount64;
    CurMs := NowMs;
    HasActiveAnim := False;
    NeedsFlush := False;

    // Enforce 30s safety timeout on pending AI requests even if FLineCache becomes empty
    if FAIPendingLine >= 0 then
    begin
      if (NowTick >= FAIPendingStartTick) and ((NowTick - FAIPendingStartTick) >= AI_TIMEOUT_MS) then
      begin
        TimedOutLine := FAIPendingLine;
        DetachAINotifier(True);
        FFeedbackLine := TimedOutLine;
        FFeedbackStartMs := CurMs;
        FFeedbackText := 'AI Timeout';
        HasActiveAnim := True;
        MarkLineDirty(TimedOutLine);
      end
      else
        HasActiveAnim := True;
    end;

    if not Assigned(FLineCache) or (FLineCache.Count = 0) or
       (FLastEditorHandle = 0) or not Winapi.Windows.IsWindow(FLastEditorHandle) then
    begin
      HidePopoverSafe;
      if (not HasActiveAnim) and Assigned(FAnimTimer) then
        FAnimTimer.Enabled := False;
      Exit;
    end;

    // Auto-dismiss stuck hover/popover when mouse leaves the editor or IDE loses focus
    if (FHoveredLine >= 0) or (FPopoverShownForLine >= 0) then
    begin
      if (not Application.Active) or (not Winapi.Windows.GetCursorPos(CursorPt)) then
      begin
        OldHovered := FHoveredLine;
        FHoveredLine := -1;
        FHoveredButton := hbNone;
        HidePopoverSafe;
        MarkLineDirty(OldHovered);
      end
      else
      begin
        Winapi.Windows.ScreenToClient(FLastEditorHandle, CursorPt);
        FindHit(CursorPt.X, CursorPt.Y, HitLine, HitBtn);
        if HitLine < 0 then
        begin
          OldHovered := FHoveredLine;
          FHoveredLine := -1;
          FHoveredButton := hbNone;
          HidePopoverSafe;
          MarkLineDirty(OldHovered);
        end
        else
          HasActiveAnim := True; // Keep lightweight watch while hovered so mouse-out is caught
      end;
    end;

    if (FFeedbackLine >= 0) then
    begin
      MarkLineDirty(FFeedbackLine);
      if (CurMs >= FFeedbackStartMs) and ((CurMs - FFeedbackStartMs) < FFeedbackDurationMs) then
        HasActiveAnim := True
      else
      begin
        FFeedbackLine := -1;
        FFeedbackText := '';
        FFeedbackCanUndo := False;
        FFeedbackDurationMs := FEEDBACK_DURATION_MS;
      end;
    end;

    // Hover button fade-in (only invalidate the single hovered line)
    if EnableAnimations and ShowHoverButtons and (FHoveredLine >= 0) and
       (CurMs >= FHoverStartMs) and ((CurMs - FHoverStartMs) <= (HOVER_FADE_MS + 20.0)) then
    begin
      MarkLineDirty(FHoveredLine);
      if (CurMs - FHoverStartMs) < HOVER_FADE_MS then
        HasActiveAnim := True;
    end;

    // Popover hover delay trigger
    if ShowErrorPopover and (FHoveredLine >= 0) and (FPopoverShownForLine <> FHoveredLine) then
    begin
      if (CurMs >= FHoverStartMs) and ((CurMs - FHoverStartMs) >= POPOVER_DELAY_MS) then
        TryShowPopoverForHoveredLine
      else
        HasActiveAnim := True;
    end;

    // Line fade-in / severity morph (dirty-rect per animating line only!)
    if EnableAnimations then
    begin
      for Pair in FLineCache do
      begin
        if ((CurMs >= Pair.Value.FirstSeenMs) and ((CurMs - Pair.Value.FirstSeenMs) <= (FADE_DURATION_MS + 20.0))) or
           ((Pair.Value.MorphStartMs > 0) and (CurMs >= Pair.Value.MorphStartMs) and ((CurMs - Pair.Value.MorphStartMs) <= (MORPH_DURATION_MS + 20.0))) then
        begin
          if Assigned(FVisibleHits) and FVisibleHits.ContainsKey(Pair.Key) then
            MarkLineDirty(Pair.Key);
          if ((CurMs - Pair.Value.FirstSeenMs) < FADE_DURATION_MS) or
             ((Pair.Value.MorphStartMs > 0) and ((CurMs - Pair.Value.MorphStartMs) < MORPH_DURATION_MS)) then
            HasActiveAnim := True;
        end;
      end;
    end;

    // Fast token pulse effect while hovering over an error message (2 cycles only, then stop)
    if EnableTokenEffect and (FHoveredLine >= 0) and
       (CurMs >= FHoverStartMs) and ((CurMs - FHoverStartMs) <= (TOKEN_PULSE_TOTAL_MS + 40.0)) then
    begin
      if (CurMs < FLastPulseInvalidateMs) or ((CurMs - FLastPulseInvalidateMs) >= 20.0) then
      begin
        FLastPulseInvalidateMs := CurMs;
        MarkLineDirty(FHoveredLine);
      end;
      if (CurMs - FHoverStartMs) < TOKEN_PULSE_TOTAL_MS then
        HasActiveAnim := True;
    end;

    if NeedsFlush then
      Winapi.Windows.UpdateWindow(FLastEditorHandle);

    if not HasActiveAnim and Assigned(FAnimTimer) then
      FAnimTimer.Enabled := False;
  except
    FHoveredLine := -1;
    FHoveredButton := hbNone;
    FFeedbackLine := -1;
    HidePopoverSafe;
    if Assigned(FAnimTimer) then
      FAnimTimer.Enabled := False;
  end;
end;

procedure TTulipErrorInline.DrawInlineErrorNew(const Rect: TRect; const Context: INTACodeEditorPaintContext);
var
  Canvas: TCanvas;
  EditorWidth: Integer;
  MaxRight, MinPillW: Integer;
  TargetRect: TRect;
  TextRect: TRect;
  CountRect: TRect;
  HitInfo: TPaintedErrorHit;
  msgtextColor: TColor;
  msgbgColor: TColor;
  borderColor: TColor;
  accentColor: TColor;
  DisplayText, CountStr: string;
  ErrorData: TErrorLineCache;
  TextW, TextH, CountBadgeW: Integer;
  SavedDC: Integer;
  DrawFlags: Cardinal;
  OldFontName: TFontName;
  OldFontSize: Integer;
  OldFontStyle: TFontStyles;
  OldFontColor: TColor;
  OldBrushColor: TColor;
  OldBrushStyle: TBrushStyle;
  OldPenColor: TColor;
  OldPenWidth: Integer;
  OldPenStyle: TPenStyle;
  CurMs, ElapsedMs: Double;
  FadeT, MorphT, FeedbackBlend, HoverT: Single;
  SlideOffset: Integer;
  IsHovered, IsFeedback, DrawButtons, ShowCountBadge, HasFixBtn, DrawUndoBtn: Boolean;
  BgFactor, BorderFactor: Single;
  SepX, BtnY, BtnH, ActiveStripW, NextBtnX: Integer;

  procedure DrawMiniButton(const ABtnRect: TRect; const ACaption: string; const AIsBtnHover: Boolean);
  var
    BtnTextRect: TRect;
    BtnBg, BtnBorder, BtnText: TColor;
  begin
    if AIsBtnHover then
    begin
      BtnBg := TFluentColorHelper.Lerp(msgbgColor, accentColor, 0.28 * HoverT);
      BtnBorder := TFluentColorHelper.Lerp(msgbgColor, accentColor, 0.55 * HoverT);
      BtnText := TFluentColorHelper.Lerp(msgbgColor, EnsureReadableContrast(msgtextColor, BtnBg, 4.5), HoverT);
    end
    else
    begin
      BtnBg := TFluentColorHelper.Lerp(msgbgColor, accentColor, 0.08 * HoverT);
      BtnBorder := TFluentColorHelper.Lerp(msgbgColor, borderColor, 0.65 * HoverT);
      BtnText := TFluentColorHelper.Lerp(msgbgColor, EnsureReadableContrast(msgtextColor, BtnBg, 4.5), 0.9 * HoverT);
    end;

    Canvas.Brush.Color := BtnBg;
    Canvas.Brush.Style := bsSolid;
    Canvas.Pen.Color := BtnBorder;
    Canvas.Pen.Width := 1;
    Canvas.RoundRect(ABtnRect, 5, 5);

    BtnTextRect := ABtnRect;
    Canvas.Font.Color := BtnText;
    Canvas.Brush.Style := bsClear;
    Winapi.Windows.DrawText(Canvas.Handle, PChar(ACaption), -1, BtnTextRect,
      DT_NOPREFIX or DT_SINGLELINE or DT_VCENTER or DT_CENTER);
  end;

begin
  if not Assigned(FLineCache) or not FLineCache.TryGetValue(Context.EditorLineNum, ErrorData) then
    Exit;

  if ErrorData.Text.IsEmpty then
    Exit;

  case ErrorData.Severity of
    1: if not ErrorInfo.Enabled then Exit;
    2: if not WarningInfo.Enabled then Exit;
    3, 4: if not HintInfo.Enabled then Exit;
  else
    Exit;
  end;

  msgtextColor := GetSeverityColor(ErrorData.Severity);

  // Choose compact primary text vs concatenated text according to user setting
  ShowCountBadge := CompactMultiErrors and (Length(ErrorData.Items) > 1);
  if ShowCountBadge then
    DisplayText := ErrorData.Items[0].Text
  else
    DisplayText := ErrorData.Text;

  Canvas := Context.Canvas;
  if (Canvas = nil) or (Canvas.Handle = 0) then
    Exit;

  if Assigned(Context.EditControl) and (Context.EditControl.ClientWidth > 100) then
  begin
    EditorWidth := Context.EditControl.ClientWidth;
    if Context.EditControl.HandleAllocated then
    begin
      FLastEditorHandle := Context.EditControl.Handle;
      TrackEditorHandle(FLastEditorHandle);
    end;
  end
  else
    EditorWidth := 1920;

  CurMs := NowMs;

  // Smooth color morph when severity changes on an existing line
  if EnableAnimations and (ErrorData.MorphStartMs > 0) and (CurMs >= ErrorData.MorphStartMs) and
     ((CurMs - ErrorData.MorphStartMs) < MORPH_DURATION_MS) then
  begin
    ElapsedMs := CurMs - ErrorData.MorphStartMs;
    MorphT := EnsureRange(TFluentEaseEvaluator.Evaluate(TFluentEase.OutCubic, ElapsedMs / MORPH_DURATION_MS), 0.0, 1.0);
    msgtextColor := TFluentColorHelper.Lerp(GetSeverityColor(ErrorData.PrevSeverity), msgtextColor, MorphT);
    EnsureAnimTimerRunning;
  end;

  // Feedback confirmation pulse or pending AI request
  IsFeedback := (Context.EditorLineNum = FFeedbackLine) and (CurMs >= FFeedbackStartMs) and
                ((CurMs - FFeedbackStartMs) < FFeedbackDurationMs);
  DrawUndoBtn := IsFeedback and FFeedbackCanUndo and CanUndoLastQuickFix(FLastFile);
  if (not IsFeedback) and (Context.EditorLineNum = FAIPendingLine) then
  begin
    ShowCountBadge := False;
    DisplayText := 'Asking AI...';
  end
  else if IsFeedback then
  begin
    ShowCountBadge := False;
    ElapsedMs := CurMs - FFeedbackStartMs;
    if (not EnableAnimations) or (ElapsedMs < (FFeedbackDurationMs - FEEDBACK_FADE_MS)) then
    begin
      msgtextColor := FEEDBACK_GREEN_COLOR;
      DisplayText := FFeedbackText;
    end
    else
    begin
      DisplayText := FFeedbackText;
      FeedbackBlend := EnsureRange(
        TFluentEaseEvaluator.Evaluate(TFluentEase.OutCubic,
          (ElapsedMs - (FFeedbackDurationMs - FEEDBACK_FADE_MS)) / FEEDBACK_FADE_MS),
        0.0, 1.0);
      msgtextColor := TFluentColorHelper.Lerp(FEEDBACK_GREEN_COLOR, msgtextColor, FeedbackBlend);
    end;
    EnsureAnimTimerRunning;
  end;

  IsHovered := (Context.EditorLineNum = FHoveredLine) and
               (ShowHoverButtons or ShowErrorPopover or (ErrorClickAction <> caNone));
  DrawButtons := ShowHoverButtons and IsHovered and (not IsFeedback) and (Context.EditorLineNum <> FAIPendingLine);
  HasFixBtn := DrawButtons and EnableQuickFix and HasQuickFixForItems(ErrorData.Items);

  if FHasActiveAI then
    ActiveStripW := BTN_STRIP_AI_W
  else
    ActiveStripW := BTN_STRIP_NO_AI_W;
  if HasFixBtn then
    Inc(ActiveStripW, BTN_FIX_W + BTN_GAP);

  HoverT := 1.0;
  if EnableAnimations and DrawButtons then
  begin
    if (CurMs >= FHoverStartMs) and ((CurMs - FHoverStartMs) < HOVER_FADE_MS) then
    begin
      HoverT := EnsureRange(
        TFluentEaseEvaluator.Evaluate(TFluentEase.OutCubic, (CurMs - FHoverStartMs) / HOVER_FADE_MS),
        0.0, 1.0);
      EnsureAnimTimerRunning;
    end;
  end;

  if IsHovered then
  begin
    BgFactor := 0.20;
    BorderFactor := 0.58;
  end
  else
  begin
    BgFactor := 0.14;
    BorderFactor := 0.35;
  end;

  accentColor := msgtextColor;
  msgbgColor  := TFluentColorHelper.Lerp(FEditorBgColor, msgtextColor, BgFactor);
  borderColor := TFluentColorHelper.Lerp(FEditorBgColor, msgtextColor, BorderFactor);
  // Guarantee WCAG AA >= 4.5:1 contrast for text against the pill background
  msgtextColor := EnsureReadableContrast(msgtextColor, msgbgColor, 4.5);

  // Silky-smooth Fade-In + subtle 10px horizontal slide (220ms OutCubic, zero bounce)
  SlideOffset := 0;
  if EnableAnimations and (CurMs >= ErrorData.FirstSeenMs) and ((CurMs - ErrorData.FirstSeenMs) < FADE_DURATION_MS) then
  begin
    ElapsedMs := CurMs - ErrorData.FirstSeenMs;
    FadeT := EnsureRange(TFluentEaseEvaluator.Evaluate(TFluentEase.OutCubic, ElapsedMs / FADE_DURATION_MS), 0.0, 1.0);
    SlideOffset := Round((1.0 - FadeT) * SLIDE_OFFSET_PX);

    msgbgColor   := TFluentColorHelper.Lerp(FEditorBgColor, msgbgColor, FadeT);
    borderColor  := TFluentColorHelper.Lerp(FEditorBgColor, borderColor, FadeT);
    msgtextColor := TFluentColorHelper.Lerp(FEditorBgColor, msgtextColor, FadeT);
    accentColor  := TFluentColorHelper.Lerp(FEditorBgColor, accentColor, FadeT);

    EnsureAnimTimerRunning;
  end;

  SavedDC := SaveDC(Canvas.Handle);
  if SavedDC = 0 then
    Exit;

  // Preserve full TCanvas internal state to avoid visual corruption
  OldFontName := Canvas.Font.Name;
  OldFontSize := Canvas.Font.Size;
  OldFontStyle := Canvas.Font.Style;
  OldFontColor := Canvas.Font.Color;
  OldBrushColor := Canvas.Brush.Color;
  OldBrushStyle := Canvas.Brush.Style;
  OldPenColor := Canvas.Pen.Color;
  OldPenWidth := Canvas.Pen.Width;
  OldPenStyle := Canvas.Pen.Style;
  try
    Canvas.Font.Color := msgtextColor;

    CountBadgeW := 0;
    CountStr := '';
    if ShowCountBadge then
    begin
      CountStr := IntToStr(Length(ErrorData.Items));
      CountBadgeW := Max(18, Canvas.TextWidth(CountStr) + 10) + 5;
    end;

    // Left padding (8) + CountBadge + Text + Right padding (10)
    TextW := Canvas.TextWidth(DisplayText) + 18 + CountBadgeW;
    if DrawButtons then
      Inc(TextW, ActiveStripW)
    else if DrawUndoBtn then
      Inc(TextW, BTN_UNDO_W + 10);

    TextH := Canvas.TextHeight(DisplayText) + 2;

    TargetRect.Top := Rect.Top + (Rect.Height - TextH) div 2;
    TargetRect.Bottom := TargetRect.Top + TextH;

    if TargetRect.Top < Rect.Top then
      TargetRect.Top := Rect.Top;
    if TargetRect.Bottom > Rect.Bottom then
      TargetRect.Bottom := Rect.Bottom;

    // Viewport Clamping: never let pill or quick action buttons overflow off-screen
    MaxRight := Max(160, EditorWidth - 12);
    if DrawButtons then
      MinPillW := ActiveStripW + CountBadgeW + 76
    else
      MinPillW := CountBadgeW + 64;

    if ErrorAlign = eaRight then
    begin
      TargetRect.Right := Min(MaxRight, EditorWidth - Integer(ErrorIndent));
      TargetRect.Left := TargetRect.Right - TextW;
      if TargetRect.Left < FCodeLineWidth + 10 then
        TargetRect.Left := FCodeLineWidth + 10;
      if TargetRect.Right - TargetRect.Left < MinPillW then
        TargetRect.Left := Max(12, TargetRect.Right - MinPillW);
    end
    else
    begin
      TargetRect.Left := FCodeLineWidth + Integer(ErrorIndent);
      TargetRect.Right := TargetRect.Left + TextW;
      if TargetRect.Right > MaxRight then
      begin
        TargetRect.Right := MaxRight;
        if TargetRect.Right - TargetRect.Left < MinPillW then
          TargetRect.Left := Max(12, TargetRect.Right - MinPillW);
      end;
    end;

    if SlideOffset <> 0 then
    begin
      TargetRect.Offset(SlideOffset, 0);
      if TargetRect.Right > MaxRight then
        TargetRect.Right := MaxRight;
    end;

    // Draw subtle pill container (border optional, hidden by default)
    Canvas.Brush.Color := msgbgColor;
    Canvas.Brush.Style := bsSolid;
    if ShowBorder then
      Canvas.Pen.Color := borderColor
    else
      Canvas.Pen.Color := msgbgColor;
    Canvas.Pen.Width := 1;
    Canvas.Pen.Style := psSolid;
    Canvas.RoundRect(TargetRect, 8, 8);

    // Prepare hit record (LineRect stores the 1-line strip for fast dirty-rect invalidation)
    HitInfo := Default(TPaintedErrorHit);
    HitInfo.LineRect := TRect.Create(0, Rect.Top - 1, Max(EditorWidth, TargetRect.Right + 16), Rect.Bottom + 1);
    HitInfo.PillRect := TargetRect;

    // Optional compact multi-error count badge (e.g. "2")
    TextRect := TargetRect;
    if ShowCountBadge then
    begin
      BtnH := Max(12, TargetRect.Height - 4);
      BtnY := TargetRect.Top + (TargetRect.Height - BtnH) div 2;
      CountRect := TRect.Create(TargetRect.Left + 6, BtnY, TargetRect.Left + 6 + (CountBadgeW - 5), BtnY + BtnH);

      var CountBg := TFluentColorHelper.Lerp(msgbgColor, accentColor, 0.28);
      Canvas.Brush.Color := CountBg;
      Canvas.Brush.Style := bsSolid;
      Canvas.Pen.Color := TFluentColorHelper.Lerp(msgbgColor, accentColor, 0.45);
      Canvas.RoundRect(CountRect, 6, 6);

      Canvas.Font.Name := 'Segoe UI';
      Canvas.Font.Size := 8;
      Canvas.Font.Style := [fsBold];
      Canvas.Font.Color := EnsureReadableContrast(msgtextColor, CountBg, 4.5);
      Canvas.Brush.Style := bsClear;
      Winapi.Windows.DrawText(Canvas.Handle, PChar(CountStr), -1, CountRect,
        DT_NOPREFIX or DT_SINGLELINE or DT_VCENTER or DT_CENTER);

      // Restore editor font for error message text
      Canvas.Font.Name := OldFontName;
      Canvas.Font.Size := OldFontSize;
      Canvas.Font.Style := OldFontStyle;
      Canvas.Font.Color := msgtextColor;

      TextRect.Left := CountRect.Right + 6;
    end
    else
      TextRect.Left := TargetRect.Left + 8;

    if DrawButtons then
      TextRect.Right := TargetRect.Right - ActiveStripW
    else if DrawUndoBtn then
      TextRect.Right := TargetRect.Right - (BTN_UNDO_W + 10)
    else
      TextRect.Right := TargetRect.Right - 8;

    if TextRect.Right < TextRect.Left then
      TextRect.Right := TextRect.Left;

    HitInfo.IsTruncated := Canvas.TextWidth(DisplayText) > TextRect.Width;

    DrawFlags := DT_NOPREFIX or DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_LEFT;

    Canvas.Brush.Style := bsClear;
    if TextRect.Width > 6 then
      Winapi.Windows.DrawText(Canvas.Handle, PChar(DisplayText), -1, TextRect, DrawFlags);

    // Draw Quick Fix Undo button inside feedback pill
    if DrawUndoBtn and (TargetRect.Width >= BTN_UNDO_W + 30) then
    begin
      BtnH := Max(12, TargetRect.Height - 4);
      BtnY := TargetRect.Top + (TargetRect.Height - BtnH) div 2;
      HitInfo.UndoRect := TRect.Create(TargetRect.Right - BTN_UNDO_W - 5, BtnY,
        TargetRect.Right - 5, BtnY + BtnH);

      Canvas.Font.Name := 'Segoe UI';
      Canvas.Font.Size := 8;
      Canvas.Font.Style := [fsBold];
      HoverT := 1.0;
      DrawMiniButton(HitInfo.UndoRect, 'Undo', FHoveredButton = hbUndo);
    end;

    // Draw hover quick action buttons ([Fix] | Copy | [AI] | Web)
    if DrawButtons and (TargetRect.Width >= ActiveStripW + 12) then
    begin
      SepX := TargetRect.Right - ActiveStripW + 2;
      Canvas.Pen.Color := TFluentColorHelper.Lerp(msgbgColor, borderColor, 0.7 * HoverT);
      Canvas.Pen.Width := 1;
      Canvas.MoveTo(SepX, TargetRect.Top + 3);
      Canvas.LineTo(SepX, TargetRect.Bottom - 3);

      BtnH := Max(12, TargetRect.Height - 4);
      BtnY := TargetRect.Top + (TargetRect.Height - BtnH) div 2;
      NextBtnX := SepX + 5;

      if HasFixBtn then
      begin
        HitInfo.FixRect := TRect.Create(NextBtnX, BtnY, NextBtnX + BTN_FIX_W, BtnY + BtnH);
        NextBtnX := HitInfo.FixRect.Right + BTN_GAP;
      end
      else
        HitInfo.FixRect := TRect.Empty;

      HitInfo.CopyRect := TRect.Create(NextBtnX, BtnY, NextBtnX + BTN_COPY_W, BtnY + BtnH);
      NextBtnX := HitInfo.CopyRect.Right + BTN_GAP;

      if FHasActiveAI then
      begin
        HitInfo.AIRect := TRect.Create(NextBtnX, BtnY, NextBtnX + BTN_AI_W, BtnY + BtnH);
        NextBtnX := HitInfo.AIRect.Right + BTN_GAP;
      end
      else
        HitInfo.AIRect := TRect.Empty;

      HitInfo.SearchRect := TRect.Create(NextBtnX, BtnY, NextBtnX + BTN_SEARCH_W, BtnY + BtnH);

      Canvas.Font.Name := 'Segoe UI';
      Canvas.Font.Size := 8;
      Canvas.Font.Style := [];

      if HasFixBtn then
      begin
        Canvas.Font.Style := [fsBold];
        DrawMiniButton(HitInfo.FixRect, 'Fix', FHoveredButton = hbFix);
        Canvas.Font.Style := [];
      end;
      DrawMiniButton(HitInfo.CopyRect, 'Copy', FHoveredButton = hbCopy);
      if FHasActiveAI then
        DrawMiniButton(HitInfo.AIRect, 'AI', FHoveredButton = hbAI);
      DrawMiniButton(HitInfo.SearchRect, 'Web', FHoveredButton = hbSearch);
    end;

    // Record pill & button hit rects
    if Assigned(FVisibleHits) then
      FVisibleHits.AddOrSetValue(Context.EditorLineNum, HitInfo);
  finally
    // Restore TCanvas internal properties
    Canvas.Font.Name := OldFontName;
    Canvas.Font.Size := OldFontSize;
    Canvas.Font.Style := OldFontStyle;
    Canvas.Font.Color := OldFontColor;
    Canvas.Brush.Color := OldBrushColor;
    Canvas.Brush.Style := OldBrushStyle;
    Canvas.Pen.Color := OldPenColor;
    Canvas.Pen.Width := OldPenWidth;
    Canvas.Pen.Style := OldPenStyle;
    // Restore GDI Device Context
    RestoreDC(Canvas.Handle, SavedDC);
  end;
end;

procedure TTulipErrorInline.EditorElided(const Editor: TWinControl; const LogicalLineNum: Integer);
begin
  HidePopoverSafe;
end;

procedure TTulipErrorInline.EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  HitLine: Integer;
  HitBtn: TInlineHoverButton;
  ErrorData: TErrorLineCache;
  ActionToRun: TErrorClickAction;
begin
  HidePopoverSafe;
  if Button <> mbLeft then
    Exit;

  try
    if Assigned(Editor) and Editor.HandleAllocated then
      FLastEditorHandle := Editor.Handle;

    FindHit(X, Y, HitLine, HitBtn);
    if (HitLine >= 0) and Assigned(FLineCache) and FLineCache.TryGetValue(HitLine, ErrorData) then
    begin
      case HitBtn of
        hbUndo:
          begin
            ExecuteQuickFixUndo(HitLine);
            Exit;
          end;
        hbFix:
          begin
            ExecuteQuickFix(HitLine, ErrorData);
            Exit;
          end;
        hbCopy:   ActionToRun := caCopy;
        hbAI:     ActionToRun := caAskIDEAI;
        hbSearch: ActionToRun := caSearchOnline;
      else
        begin
          if ErrorClickAction = caNone then
            Exit;
          if ssCtrl in Shift then
            ActionToRun := caSearchOnline
          else if ssShift in Shift then
            ActionToRun := caAskIDEAI
          else
            ActionToRun := ErrorClickAction;
        end;
      end;

      ExecuteClickAction(ActionToRun, HitLine, ErrorData);
    end;
  except
  end;
end;

procedure TTulipErrorInline.EditorMouseMove(const Editor: TWinControl; Shift: TShiftState; X, Y: Integer);
var
  NewHoveredLine, PrevHoveredLine: Integer;
  NewHoveredBtn: TInlineHoverButton;
begin
  try
    if (not ShowHoverButtons) and (not ShowErrorPopover) and (ErrorClickAction = caNone) then
    begin
      if FHoveredLine <> -1 then
      begin
        PrevHoveredLine := FHoveredLine;
        FHoveredLine := -1;
        FHoveredButton := hbNone;
        HidePopoverSafe;
        InvalidateLine(PrevHoveredLine, True);
      end;
      Exit;
    end;

    if Assigned(Editor) and Editor.HandleAllocated then
      FLastEditorHandle := Editor.Handle;

    FindHit(X, Y, NewHoveredLine, NewHoveredBtn);
    if NewHoveredLine <> FHoveredLine then
    begin
      PrevHoveredLine := FHoveredLine;
      FHoveredLine := NewHoveredLine;
      FHoveredButton := NewHoveredBtn;
      HidePopoverSafe;
      if FHoveredLine >= 0 then
      begin
        FHoverStartMs := NowMs;
        EnsureAnimTimerRunning;
      end;
      if PrevHoveredLine >= 0 then
        InvalidateLine(PrevHoveredLine, False);
      if FHoveredLine >= 0 then
        InvalidateLine(FHoveredLine, False);
      Winapi.Windows.UpdateWindow(FLastEditorHandle);
    end
    else if NewHoveredBtn <> FHoveredButton then
    begin
      FHoveredButton := NewHoveredBtn;
      HidePopoverSafe;
      if FHoveredButton = hbFix then
      begin
        FHoverStartMs := NowMs;
        EnsureAnimTimerRunning;
      end;
      InvalidateLine(FHoveredLine, True);
    end;
  except
  end;
end;

procedure TTulipErrorInline.EditorMouseUp(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
end;

procedure TTulipErrorInline.EditorResized(const Editor: TWinControl);
begin
  HidePopoverSafe;
end;

procedure TTulipErrorInline.EditorScrolled(const Editor: TWinControl; const Direction: TCodeEditorScrollDirection);
begin
  HidePopoverSafe;
  if Assigned(FVisibleHits) then
    FVisibleHits.Clear;
  FHoveredLine := -1;
  FHoveredButton := hbNone;
end;

procedure TTulipErrorInline.EditorUnElided(const Editor: TWinControl; const LogicalLineNum: Integer);
begin
  HidePopoverSafe;
end;

procedure TTulipErrorInline.EndPaint(const Editor: TWinControl);
begin
end;

procedure TTulipErrorInline.PaintGutter(const Rect: TRect; const Stage: TPaintGutterStage; const BeforeEvent: Boolean;
    var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
begin
end;

procedure TTulipErrorInline.PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
    var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  View: IOTAEditView;
  NowTick: UInt64;
begin
  NowTick := GetTickCount64;

  // Self-Healing mechanism: automatically resets error counter after 2 seconds
  if (FPaintErrorCount > 0) and ((NowTick - FLastErrorCheckTime) > 2000) then
  begin
    FPaintErrorCount := 0;
    FLastErrorCheckTime := NowTick;
  end;

  if FPaintErrorCount > 10 then
    Exit;

  try
    if Stage = plsBackground then
      FCodeLineWidth := Rect.Left;

    if (Stage = plsEndPaint) and not BeforeEvent then
    begin
      View := Context.EditView;
      if (View = nil) or (View.Buffer = nil) then
        Exit;

      UpdateErrors(View.Buffer);

      if Length(FErrors) = 0 then
        Exit;

      DrawInlineErrorNew(Rect, Context);
      FPaintErrorCount := 0;
    end;
  except
    Inc(FPaintErrorCount);
    FLastErrorCheckTime := NowTick;
  end;
end;

procedure TTulipErrorInline.PaintText(const Rect: TRect; const ColNum: SmallInt; const Text: string;
    const SyntaxCode: TOTASyntaxCode; const Hilight, BeforeEvent: Boolean; var AllowDefaultPainting: Boolean;
    const Context: INTACodeEditorPaintContext);
var
  ErrorData: TErrorLineCache;
  I, CharIdx, EndIdx, WordX, WordW, SavedDC: Integer;
  SevColor, GlowBg, OldBrushColor, OldFontColor: TColor;
  OldBrushStyle: TBrushStyle;
  PulseT: Single;
  ElapsedPulseMs: Double;
  Canvas: TCanvas;
  PrefixStr, ErrWord: string;
  WordRect: TRect;
begin
  if Rect.Right > FCodeLineWidth then
    FCodeLineWidth := Rect.Right;

  if BeforeEvent or (not EnableTokenEffect) or Hilight or
     (Context.EditorLineNum <> FHoveredLine) or
     (not Assigned(FLineCache)) or Text.Trim.IsEmpty then
    Exit;

  ElapsedPulseMs := NowMs - FHoverStartMs;
  if (ElapsedPulseMs < 0) or (ElapsedPulseMs >= TOKEN_PULSE_TOTAL_MS) then
    Exit;

  if not FLineCache.TryGetValue(Context.EditorLineNum, ErrorData) then
    Exit;

  Canvas := Context.Canvas;
  if (Canvas = nil) or (Canvas.Handle = 0) then
    Exit;

  for I := Low(ErrorData.Items) to High(ErrorData.Items) do
  begin
    if (ErrorData.Items[I].StartCol >= ColNum) and
       (ErrorData.Items[I].StartCol < ColNum + Length(Text)) then
    begin
      case ErrorData.Items[I].Severity of
        1: if not ErrorInfo.Enabled then Continue;
        2: if not WarningInfo.Enabled then Continue;
        3, 4: if not HintInfo.Enabled then Continue;
      else
        Continue;
      end;

      CharIdx := ErrorData.Items[I].StartCol - ColNum + 1;
      if (CharIdx < 1) or (CharIdx > Length(Text)) then
        Continue;

      EndIdx := CharIdx;
      if CharInSet(Text[CharIdx], ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
      begin
        while (EndIdx < Length(Text)) and CharInSet(Text[EndIdx + 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
          Inc(EndIdx);
      end;

      ErrWord := Copy(Text, CharIdx, EndIdx - CharIdx + 1);
      if ErrWord.Trim.IsEmpty then
        Continue;

      PrefixStr := Copy(Text, 1, CharIdx - 1);
      WordX := Rect.Left + Canvas.TextWidth(PrefixStr);
      WordW := Canvas.TextWidth(ErrWord);
      if WordW <= 0 then
        Continue;

      WordRect := TRect.Create(WordX, Rect.Top, Min(Rect.Right, WordX + WordW), Rect.Bottom);

      SavedDC := SaveDC(Canvas.Handle);
      if SavedDC = 0 then
        Continue;

      OldBrushColor := Canvas.Brush.Color;
      OldBrushStyle := Canvas.Brush.Style;
      OldFontColor := Canvas.Font.Color;
      try
        SevColor := GetSeverityColor(ErrorData.Items[I].Severity);
        var CycleFrac: Single := Frac(ElapsedPulseMs / TOKEN_PULSE_CYCLE_MS);
        if CycleFrac <= 0.5 then
          PulseT := TFluentEaseEvaluator.Evaluate(TFluentEase.InOutSine, CycleFrac * 2.0)
        else
          PulseT := TFluentEaseEvaluator.Evaluate(TFluentEase.InOutSine, (1.0 - CycleFrac) * 2.0);
        GlowBg := TFluentColorHelper.Lerp(FEditorBgColor, SevColor, 0.10 + 0.28 * PulseT);

        Canvas.Brush.Color := GlowBg;
        Canvas.Brush.Style := bsSolid;
        Canvas.FillRect(WordRect);

        Canvas.Font.Color := TFluentColorHelper.Lerp(
          OldFontColor,
          EnsureReadableContrast(SevColor, GlowBg, 4.5),
          0.35 + 0.65 * PulseT
        );
        Canvas.Brush.Style := bsClear;
        Winapi.Windows.DrawText(Canvas.Handle, PChar(ErrWord), Length(ErrWord), WordRect,
          DT_NOPREFIX or DT_SINGLELINE or DT_LEFT or DT_TOP);
      finally
        Canvas.Brush.Color := OldBrushColor;
        Canvas.Brush.Style := OldBrushStyle;
        Canvas.Font.Color := OldFontColor;
        RestoreDC(Canvas.Handle, SavedDC);
      end;
      EnsureAnimTimerRunning;
    end;
  end;
end;

function TTulipErrorInline.UIOptions: TCodeEditorUIOptions;
begin
  Result := [];
end;

procedure TTulipErrorInline.UpdateErrors(const Buffer: IOTAEditBuffer);
var
  Module: IOTAModule;
  ModuleErrors: IOTAModuleErrors;
  LCache, OldCacheEntry: TErrorLineCache;
  OldCache: TDictionary<Integer, TErrorLineCache>;
  NewItem, SwapItem: TErrorItem;
  CurrentTick: UInt64;
  CurrentMs: Double;
  CleanMsg: string;
  IsSameFile: Boolean;
  LineNum, ItemIdx: Integer;
begin
  if Buffer = nil then
  begin
    SetLength(FErrors, 0);
    if Assigned(FLineCache) then
      FLineCache.Clear;
    if Assigned(FVisibleHits) then
      FVisibleHits.Clear;
    FHoveredLine := -1;
    FHoveredButton := hbNone;
    HidePopoverSafe;
    Exit;
  end;

  CurrentTick := GetTickCount64;
  IsSameFile := (Buffer.FileName = FLastFile);
  if (not IsSameFile) or ((CurrentTick - FLastUpdate) > UpdateInterval) then
  begin
    if not IsSameFile then
    begin
      if Assigned(FVisibleHits) then
        FVisibleHits.Clear;
      FHoveredLine := -1;
      FHoveredButton := hbNone;
      FFeedbackLine := -1;
      HidePopoverSafe;
    end;

    FLastFile := Buffer.FileName;
    FLastUpdate := CurrentTick;
    CurrentMs := NowMs;
    FHasActiveAI := FindActiveAIPlugin <> nil;

    try
      if FEditorServices = nil then
        Supports(BorlandIDEServices, INTACodeEditorServices, FEditorServices);
      if (FEditorServices <> nil) and Assigned(FEditorServices.Options) then
        FEditorBgColor := FEditorServices.Options.BackgroundColor[atWhiteSpace];
    except
      FEditorBgColor := clWhite;
    end;

    try
      Module := Buffer.Module;
      if (Module <> nil) and Supports(Module, IOTAModuleErrors, ModuleErrors) then
      begin
        FErrors := ModuleErrors.GetErrors(Buffer.FileName);

        // Snapshot previous cache so existing error lines stay calm while typing
        OldCache := nil;
        try
          if IsSameFile and (FLineCache.Count > 0) then
            OldCache := TDictionary<Integer, TErrorLineCache>.Create(FLineCache);

          FLineCache.Clear;
          for var I := Low(FErrors) to High(FErrors) do
          begin
            CleanMsg := SanitizeErrorText(FErrors[I].Text);
            if CleanMsg.IsEmpty then
              Continue;

            NewItem.Text := CleanMsg;
            NewItem.Severity := FErrors[I].Severity;
            NewItem.StartCol := FErrors[I].Start.CharIndex + 1;

            LineNum := FErrors[I].Start.Line;
            if FLineCache.TryGetValue(LineNum, LCache) then
            begin
              LCache.Text := LCache.Text + ' '#$2022' ' + CleanMsg;
              ItemIdx := Length(LCache.Items);
              SetLength(LCache.Items, ItemIdx + 1);
              LCache.Items[ItemIdx] := NewItem;

              // Keep highest-priority error (lowest Severity number) at Items[0]
              if NewItem.Severity < LCache.Severity then
              begin
                LCache.Severity := NewItem.Severity;
                LCache.StartCol := NewItem.StartCol;
                SwapItem := LCache.Items[0];
                LCache.Items[0] := NewItem;
                LCache.Items[ItemIdx] := SwapItem;
              end;
            end
            else
            begin
              LCache := Default(TErrorLineCache);
              LCache.Text := CleanMsg;
              LCache.Severity := NewItem.Severity;
              LCache.StartCol := NewItem.StartCol;
              SetLength(LCache.Items, 1);
              LCache.Items[0] := NewItem;
              LCache.FirstSeenMs := CurrentMs;
              LCache.PrevSeverity := NewItem.Severity;
              LCache.MorphStartMs := 0;
            end;
            FLineCache.AddOrSetValue(LineNum, LCache);
          end;

          // Keep existing lines steady; only morph color smoothly if severity changed
          if Assigned(OldCache) then
          begin
            for LineNum in FLineCache.Keys.ToArray do
            begin
              LCache := FLineCache[LineNum];
              if OldCache.TryGetValue(LineNum, OldCacheEntry) then
              begin
                LCache.FirstSeenMs := OldCacheEntry.FirstSeenMs;
                if OldCacheEntry.Severity <> LCache.Severity then
                begin
                  LCache.PrevSeverity := OldCacheEntry.Severity;
                  LCache.MorphStartMs := CurrentMs;
                end
                else
                begin
                  LCache.PrevSeverity := OldCacheEntry.PrevSeverity;
                  LCache.MorphStartMs := OldCacheEntry.MorphStartMs;
                end;
                FLineCache[LineNum] := LCache;
              end;
            end;
          end;

          // Prune stale hit rects for lines that no longer have errors
          if Assigned(FVisibleHits) and (FVisibleHits.Count > 0) then
          begin
            for LineNum in FVisibleHits.Keys.ToArray do
              if not FLineCache.ContainsKey(LineNum) then
                FVisibleHits.Remove(LineNum);
          end;

          if (FPopoverShownForLine >= 0) and not FLineCache.ContainsKey(FPopoverShownForLine) then
            HidePopoverSafe;
        finally
          OldCache.Free;
        end;
      end
      else
      begin
        SetLength(FErrors, 0);
        FLineCache.Clear;
        if Assigned(FVisibleHits) then
          FVisibleHits.Clear;
        HidePopoverSafe;
      end;
    except
      SetLength(FErrors, 0);
      FLineCache.Clear;
      if Assigned(FVisibleHits) then
        FVisibleHits.Clear;
      HidePopoverSafe;
    end;
  end;
end;

procedure LoadSettings;
begin
  TulipErrorInline.common.LoadSettings;
end;

procedure Register;
var
  EditorServices: INTACodeEditorServices;
begin
  try
    LoadSettings;
    if Supports(BorlandIDEServices, INTACodeEditorServices, EditorServices) then
    begin
      if EventNotifierIndex = -1 then
      begin
        GNotifier := TTulipErrorInline.Create;
        EventNotifierIndex := EditorServices.AddEditorEventsNotifier(GNotifier);
        if EventNotifierIndex < 0 then
        begin
          GNotifier := nil;
          EventNotifierIndex := -1;
        end;
      end;
    end;
  except
    GNotifier := nil;
    EventNotifierIndex := -1;
  end;
end;

procedure Unregister;
var
  EditorServices: INTACodeEditorServices;
begin
  try
    if EventNotifierIndex >= 0 then
    begin
      if Supports(BorlandIDEServices, INTACodeEditorServices, EditorServices) then
        EditorServices.RemoveEditorEventsNotifier(EventNotifierIndex);
      EventNotifierIndex := -1;
    end;
  except
    EventNotifierIndex := -1;
  end;
  GNotifier := nil;
end;

initialization

finalization
  Unregister;
end.
