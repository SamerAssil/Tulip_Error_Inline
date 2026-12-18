unit TulipErrorInline.common;

interface

uses
  System.SysUtils, System.Win.Registry, System.UITypes, System.Math, System.Generics.Collections, Vcl.GraphUtil,
  Vcl.Graphics, Winapi.Windows, Vcl.Themes, ToolsAPI;

type
  TErrorMessageAlign = (eaLeft = 0, eaRight = 1);

  TErrorClickAction = (
    caCopy = 0,
    caAskIDEAI = 1,
    caJumpToColumn = 2,
    caSearchOnline = 3,
    caNone = 4
  );

  TAIOutputTarget = (
    aoBoth = 0,
    aoPopoverOnly = 1,
    aoMessagesOnly = 2
  );

  TQuickFixRule = (
    qfrAddMissingUnit = 0,
    qfrInitVariable = 1,
    qfrRemoveUnusedVar = 2,
    qfrInsertSemicolon = 3,
    qfrSuppressWarning = 4
  );
  TQuickFixRules = set of TQuickFixRule;

  TErrorItem = record
    Text: string;
    Severity: Integer;
    StartCol: Integer;
  end;

  TErrorLineCache = record
    Text: string;
    Severity: Integer;
    StartCol: Integer;
    Items: TArray<TErrorItem>;
    FirstSeenMs: Double;
    PrevSeverity: Integer;
    MorphStartMs: Double;
  end;

  TInfoRec = record
    Color: TColor;
    Enabled: Boolean;
  end;

var
  ErrorInfo: TInfoRec;
  WarningInfo: TInfoRec;
  HintInfo: TInfoRec;

  UpdateInterval: Cardinal;
  ErrorAlign: TErrorMessageAlign;
  ErrorIndent: Cardinal;
  ErrorClickAction: TErrorClickAction;
  ShowHoverButtons: Boolean;
  CompactMultiErrors: Boolean;
  ShowErrorPopover: Boolean;
  ShowBorder: Boolean;
  AIOutputTarget: TAIOutputTarget;
  EnableAnimations: Boolean;
  EnableQuickFix: Boolean;
  QuickFixConfirmBeforeApply: Boolean;
  QuickFixRules: TQuickFixRules;
  EnableTokenEffect: Boolean;

procedure LoadSettings;
function Brighten(AColor: TColor; aBackColor: TColor): TColor;
function RelativeLuminance(const AColor: TColor): Double;
function ContrastRatio(const AColor1, AColor2: TColor): Double;
function EnsureReadableContrast(const ATextColor, ABackgroundColor: TColor;
  const AMinRatio: Double = 4.5): TColor;
procedure TrackEditorHandle(const AHandle: HWND);
procedure RepaintAllEditors;

implementation

uses
  TulipErrorInline.consts;

var
  GEditorHandles: TList<HWND> = nil;

procedure TrackEditorHandle(const AHandle: HWND);
begin
  if AHandle = 0 then
    Exit;
  if not Assigned(GEditorHandles) then
    GEditorHandles := TList<HWND>.Create;
  if not GEditorHandles.Contains(AHandle) then
    GEditorHandles.Add(AHandle);
end;

procedure RepaintAllEditors;
var
  I: Integer;
  H: HWND;
begin
  if not Assigned(GEditorHandles) then
    Exit;

  for I := GEditorHandles.Count - 1 downto 0 do
  begin
    H := GEditorHandles[I];
    if Winapi.Windows.IsWindow(H) then
    begin
      Winapi.Windows.InvalidateRect(H, nil, False);
      Winapi.Windows.UpdateWindow(H);
    end
    else
      GEditorHandles.Delete(I);
  end;
end;

function SafeReadRegInt(const AReg: TRegistry; const AName: string; const ADefault: Integer): Integer;
begin
  Result := ADefault;
  try
    if AReg.ValueExists(AName) and (AReg.GetDataType(AName) = rdInteger) then
      Result := AReg.ReadInteger(AName);
  except
    Result := ADefault;
  end;
end;

function SafeReadRegBool(const AReg: TRegistry; const AName: string; const ADefault: Boolean): Boolean;
begin
  Result := ADefault;
  try
    if AReg.ValueExists(AName) and (AReg.GetDataType(AName) = rdInteger) then
      Result := AReg.ReadBool(AName);
  except
    Result := ADefault;
  end;
end;

procedure LoadSettings;
var
  Reg: TRegistry;
  AlignVal, ClickVal, OutVal: Integer;
begin
  // Safe default initialization
  ErrorInfo.Color := clRed;
  ErrorInfo.Enabled := True;

  WarningInfo.Color := $004080FF;
  WarningInfo.Enabled := True;

  HintInfo.Color := $00FF8000;
  HintInfo.Enabled := True;

  UpdateInterval := 1000;
  ErrorAlign := eaLeft;
  ErrorIndent := 40;
  ErrorClickAction := caCopy;
  ShowHoverButtons := True;
  CompactMultiErrors := True;
  ShowErrorPopover := True;
  ShowBorder := False;
  AIOutputTarget := aoBoth;
  EnableAnimations := True;
  EnableQuickFix := True;
  QuickFixConfirmBeforeApply := True;
  QuickFixRules := [Low(TQuickFixRule)..High(TQuickFixRule)];
  EnableTokenEffect := False;

  try
    Reg := TRegistry.Create(KEY_READ);
    try
      Reg.RootKey := HKEY_CURRENT_USER;
      if Reg.OpenKeyReadOnly(REG_KEY) then
      begin
        try
          ErrorInfo.Color := TColor(SafeReadRegInt(Reg, FONT_COLOR_ERROR, Integer(ErrorInfo.Color)));
          ErrorInfo.Enabled := SafeReadRegBool(Reg, ENABLED_ERROR, ErrorInfo.Enabled);

          WarningInfo.Color := TColor(SafeReadRegInt(Reg, FONT_COLOR_WARNING, Integer(WarningInfo.Color)));
          WarningInfo.Enabled := SafeReadRegBool(Reg, ENABLED_WARNING, WarningInfo.Enabled);

          HintInfo.Color := TColor(SafeReadRegInt(Reg, FONT_COLOR_HINT, Integer(HintInfo.Color)));
          HintInfo.Enabled := SafeReadRegBool(Reg, ENABLED_HINT, HintInfo.Enabled);

          UpdateInterval := Cardinal(EnsureRange(SafeReadRegInt(Reg, UPDATE_INTERVAL, Integer(UpdateInterval)), 100, 60000));

          AlignVal := SafeReadRegInt(Reg, ERROR_ALIGN, Ord(ErrorAlign));
          if (AlignVal >= Ord(Low(TErrorMessageAlign))) and (AlignVal <= Ord(High(TErrorMessageAlign))) then
            ErrorAlign := TErrorMessageAlign(AlignVal);

          ErrorIndent := Cardinal(EnsureRange(SafeReadRegInt(Reg, ERROR_INDENT, Integer(ErrorIndent)), 0, 500));

          ClickVal := SafeReadRegInt(Reg, CLICK_ACTION, Ord(ErrorClickAction));
          if (ClickVal >= Ord(Low(TErrorClickAction))) and (ClickVal <= Ord(High(TErrorClickAction))) then
            ErrorClickAction := TErrorClickAction(ClickVal);

          ShowHoverButtons := SafeReadRegBool(Reg, SHOW_HOVER_BUTTONS, ShowHoverButtons);
          CompactMultiErrors := SafeReadRegBool(Reg, COMPACT_MULTI_ERRORS, CompactMultiErrors);
          ShowErrorPopover := SafeReadRegBool(Reg, SHOW_ERROR_POPOVER, ShowErrorPopover);
          ShowBorder := SafeReadRegBool(Reg, SHOW_BORDER, ShowBorder);

          OutVal := SafeReadRegInt(Reg, AI_OUTPUT_TARGET, Ord(AIOutputTarget));
          if (OutVal >= Ord(Low(TAIOutputTarget))) and (OutVal <= Ord(High(TAIOutputTarget))) then
            AIOutputTarget := TAIOutputTarget(OutVal);

          EnableAnimations := SafeReadRegBool(Reg, ENABLE_ANIMATIONS, EnableAnimations);
          EnableQuickFix := SafeReadRegBool(Reg, ENABLE_QUICK_FIX, EnableQuickFix);
          QuickFixConfirmBeforeApply := SafeReadRegBool(Reg, QUICK_FIX_CONFIRM, QuickFixConfirmBeforeApply);
          EnableTokenEffect := SafeReadRegBool(Reg, ENABLE_TOKEN_EFFECT, EnableTokenEffect);

          var RulesMask := SafeReadRegInt(Reg, QUICK_FIX_RULES, -1);
          if RulesMask >= 0 then
          begin
            QuickFixRules := [];
            for var R := Low(TQuickFixRule) to High(TQuickFixRule) do
              if (RulesMask and (1 shl Ord(R))) <> 0 then
                Include(QuickFixRules, R);
          end;
        finally
          Reg.CloseKey;
        end;
      end;
    finally
      Reg.Free;
    end;
  except
    on E: Exception do
      OutputDebugString(PChar('TulipErrorInline.LoadSettings error: ' + E.Message));
  end;
end;

function Brighten(AColor: TColor; aBackColor: TColor): TColor;
var
  H, S, L: Word;
  bH, bS, bL: Word;
  NewL: Integer;
  ActualColor, b: TColor;
begin
  try
    ActualColor := ColorToRGB(AColor);
    ColorRGBToHLS(ActualColor, H, L, S);

    b := ColorToRGB(aBackColor);
    ColorRGBToHLS(b, bH, bL, bS);

    if bL > 128 then
      NewL := 225
    else
      NewL := 40;

    Result := ColorHLSToRGB(H, EnsureRange(NewL, 0, 240), S);
  except
    Result := AColor;
  end;
end;

function LinearizeChannel(const AChannel: Byte): Double; inline;
var
  S: Double;
begin
  S := AChannel / 255.0;
  if S <= 0.04045 then
    Result := S / 12.92
  else
    Result := Power((S + 0.055) / 1.055, 2.4);
end;

function RelativeLuminance(const AColor: TColor): Double;
var
  RGB: COLORREF;
begin
  RGB := ColorToRGB(AColor);
  Result :=
    0.2126 * LinearizeChannel(GetRValue(RGB)) +
    0.7152 * LinearizeChannel(GetGValue(RGB)) +
    0.0722 * LinearizeChannel(GetBValue(RGB));
end;

function ContrastRatio(const AColor1, AColor2: TColor): Double;
var
  L1, L2: Double;
begin
  L1 := RelativeLuminance(AColor1);
  L2 := RelativeLuminance(AColor2);
  if L1 > L2 then
    Result := (L1 + 0.05) / (L2 + 0.05)
  else
    Result := (L2 + 0.05) / (L1 + 0.05);
end;

function EnsureReadableContrast(const ATextColor, ABackgroundColor: TColor;
  const AMinRatio: Double): TColor;
var
  TextRGB, BgRGB, Candidate: TColor;
  H, L, S: Word;
  BgLum: Double;
  Lo, Hi, Mid, BestL: Integer;
  Darken: Boolean;
begin
  try
    TextRGB := ColorToRGB(ATextColor);
    BgRGB := ColorToRGB(ABackgroundColor);

    if ContrastRatio(TextRGB, BgRGB) >= AMinRatio then
      Exit(TextRGB);

    ColorRGBToHLS(TextRGB, H, L, S);
    BgLum := RelativeLuminance(BgRGB);
    // WCAG threshold where black vs white gives equal contrast (~0.179)
    Darken := BgLum > 0.17912878;

    if Darken then
    begin
      Lo := 0;
      Hi := L;
      BestL := 0;
      while Lo <= Hi do
      begin
        Mid := (Lo + Hi) div 2;
        Candidate := ColorHLSToRGB(H, Word(Mid), S);
        if ContrastRatio(Candidate, BgRGB) >= AMinRatio then
        begin
          BestL := Mid;
          Lo := Mid + 1; // Stay as close as possible to the original lightness
        end
        else
          Hi := Mid - 1;
      end;
      Result := ColorHLSToRGB(H, Word(BestL), S);
      // Guard against integer HLS rounding
      while (BestL > 0) and (ContrastRatio(Result, BgRGB) < AMinRatio) do
      begin
        Dec(BestL);
        Result := ColorHLSToRGB(H, Word(BestL), S);
      end;
    end
    else
    begin
      Lo := L;
      Hi := 240;
      BestL := 240;
      while Lo <= Hi do
      begin
        Mid := (Lo + Hi) div 2;
        Candidate := ColorHLSToRGB(H, Word(Mid), S);
        if ContrastRatio(Candidate, BgRGB) >= AMinRatio then
        begin
          BestL := Mid;
          Hi := Mid - 1; // Stay as close as possible to the original lightness
        end
        else
          Lo := Mid + 1;
      end;
      Result := ColorHLSToRGB(H, Word(BestL), S);
      while (BestL < 240) and (ContrastRatio(Result, BgRGB) < AMinRatio) do
      begin
        Inc(BestL);
        Result := ColorHLSToRGB(H, Word(BestL), S);
      end;
    end;

    if ContrastRatio(Result, BgRGB) < AMinRatio then
    begin
      if ContrastRatio(clBlack, BgRGB) >= ContrastRatio(clWhite, BgRGB) then
        Result := clBlack
      else
        Result := clWhite;
    end;
  except
    Result := ATextColor;
  end;
end;

initialization

finalization
  FreeAndNil(GEditorHandles);

end.
