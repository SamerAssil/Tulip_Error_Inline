unit TulipErrorInline.common;

interface

uses
  System.SysUtils, System.Win.Registry, System.UITypes, System.Math, System.Generics.Collections, Vcl.GraphUtil,
  Vcl.Graphics, Winapi.Windows, Vcl.Themes, ToolsAPI;

type
  TErrorMessageAlign = (eaLeft = 0, eaRight = 1);

  TErrorLineCache = record
    Text: string;
    Severity: Integer;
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

procedure LoadSettings;
function Brighten(AColor: TColor; aBackColor: TColor): TColor;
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

procedure LoadSettings;
var
  Reg: TRegistry;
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

  try
    Reg := TRegistry.Create(KEY_READ);
    try
      Reg.RootKey := HKEY_CURRENT_USER;
      if Reg.OpenKeyReadOnly(REG_KEY) then
      begin
        if Reg.ValueExists(FONT_COLOR_ERROR) then
          ErrorInfo.Color := TColor(Reg.ReadInteger(FONT_COLOR_ERROR));
        if Reg.ValueExists(ENABLED_ERROR) then
          ErrorInfo.Enabled := Reg.ReadBool(ENABLED_ERROR);

        if Reg.ValueExists(FONT_COLOR_WARNING) then
          WarningInfo.Color := TColor(Reg.ReadInteger(FONT_COLOR_WARNING));
        if Reg.ValueExists(ENABLED_WARNING) then
          WarningInfo.Enabled := Reg.ReadBool(ENABLED_WARNING);

        if Reg.ValueExists(FONT_COLOR_HINT) then
          HintInfo.Color := TColor(Reg.ReadInteger(FONT_COLOR_HINT));
        if Reg.ValueExists(ENABLED_HINT) then
          HintInfo.Enabled := Reg.ReadBool(ENABLED_HINT);

        if Reg.ValueExists(UPDATE_INTERVAL) then
          UpdateInterval := EnsureRange(Reg.ReadInteger(UPDATE_INTERVAL), 100, 60000);

        if Reg.ValueExists(ERROR_ALIGN) then
        begin
          var AlignVal := Reg.ReadInteger(ERROR_ALIGN);
          if (AlignVal >= Ord(Low(TErrorMessageAlign))) and (AlignVal <= Ord(High(TErrorMessageAlign))) then
            ErrorAlign := TErrorMessageAlign(AlignVal)
          else
            ErrorAlign := eaLeft;
        end;

        if Reg.ValueExists(ERROR_INDENT) then
          ErrorIndent := EnsureRange(Reg.ReadInteger(ERROR_INDENT), 0, 500);

        Reg.CloseKey;
      end;
    finally
      Reg.Free;
    end;
  except
    // Safe fallback retains defaults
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

initialization

finalization
  FreeAndNil(GEditorHandles);

end.
