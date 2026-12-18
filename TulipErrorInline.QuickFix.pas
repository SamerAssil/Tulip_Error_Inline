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

unit TulipErrorInline.QuickFix;

interface

uses
  System.SysUtils, System.Classes, System.StrUtils, System.Math,
  Winapi.Windows, ToolsAPI,
  TulipErrorInline.common;

type
  TQuickFixPlan = record
    Valid: Boolean;
    Rule: TQuickFixRule;
    FileName: string;
    Title: string;
    Reason: string;
    TargetLine: Integer;
    BeforeText: string;
    AfterText: string;
    InsertLine: Integer;
    ReplaceLineCount: Integer;
    NewLinesText: string;
  end;

  TQuickFixUndoState = record
    Active: Boolean;
    FileName: string;
    InsertLine: Integer;
    OriginalUtf8: UTF8String;
    AppliedUtf8: UTF8String;
  end;

function HasQuickFixForItems(const AItems: TArray<TErrorItem>): Boolean;
function BuildQuickFixPlan(const AFileName: string; const ALineNum: Integer;
  const AItems: TArray<TErrorItem>): TQuickFixPlan;
function ApplyQuickFixPlan(const APlan: TQuickFixPlan; out AErrorMsg: string): Boolean;
function CanUndoLastQuickFix(const AFileName: string): Boolean;
function UndoLastQuickFix(const AFileName: string; out AErrorMsg: string): Boolean;
procedure ClearQuickFixUndo;

implementation

type
  TIdentUnitPair = record
    Ident: string;
    UnitName: string;
  end;

  TWarnCodePair = record
    Code: string;
    Directive: string;
  end;

const
  // Lightweight static map of high-frequency Delphi RTL/VCL/FMX identifiers
  IDENT_UNIT_MAP: array[0..95] of TIdentUnitPair = (
    (Ident: 'TStringList'; UnitName: 'System.Classes'),
    (Ident: 'TStream'; UnitName: 'System.Classes'),
    (Ident: 'TMemoryStream'; UnitName: 'System.Classes'),
    (Ident: 'TFileStream'; UnitName: 'System.Classes'),
    (Ident: 'TStringStream'; UnitName: 'System.Classes'),
    (Ident: 'TBytesStream'; UnitName: 'System.Classes'),
    (Ident: 'TThread'; UnitName: 'System.Classes'),
    (Ident: 'TComponent'; UnitName: 'System.Classes'),
    (Ident: 'TPersistent'; UnitName: 'System.Classes'),
    (Ident: 'TStringBuilder'; UnitName: 'System.SysUtils'),
    (Ident: 'FreeAndNil'; UnitName: 'System.SysUtils'),
    (Ident: 'Supports'; UnitName: 'System.SysUtils'),
    (Ident: 'Format'; UnitName: 'System.SysUtils'),
    (Ident: 'IntToStr'; UnitName: 'System.SysUtils'),
    (Ident: 'StrToInt'; UnitName: 'System.SysUtils'),
    (Ident: 'StrToIntDef'; UnitName: 'System.SysUtils'),
    (Ident: 'FloatToStr'; UnitName: 'System.SysUtils'),
    (Ident: 'DateTimeToStr'; UnitName: 'System.SysUtils'),
    (Ident: 'Now'; UnitName: 'System.SysUtils'),
    (Ident: 'SameText'; UnitName: 'System.SysUtils'),
    (Ident: 'FileExists'; UnitName: 'System.SysUtils'),
    (Ident: 'DirectoryExists'; UnitName: 'System.SysUtils'),
    (Ident: 'ExtractFileName'; UnitName: 'System.SysUtils'),
    (Ident: 'ExtractFilePath'; UnitName: 'System.SysUtils'),
    (Ident: 'IncludeTrailingPathDelimiter'; UnitName: 'System.SysUtils'),
    (Ident: 'TEncoding'; UnitName: 'System.SysUtils'),
    (Ident: 'Exception'; UnitName: 'System.SysUtils'),
    (Ident: 'SplitString'; UnitName: 'System.StrUtils'),
    (Ident: 'ContainsText'; UnitName: 'System.StrUtils'),
    (Ident: 'StartsText'; UnitName: 'System.StrUtils'),
    (Ident: 'EndsText'; UnitName: 'System.StrUtils'),
    (Ident: 'ReplaceText'; UnitName: 'System.StrUtils'),
    (Ident: 'IfThen'; UnitName: 'System.StrUtils'),
    (Ident: 'EnsureRange'; UnitName: 'System.Math'),
    (Ident: 'Max'; UnitName: 'System.Math'),
    (Ident: 'Min'; UnitName: 'System.Math'),
    (Ident: 'InRange'; UnitName: 'System.Math'),
    (Ident: 'Ceil'; UnitName: 'System.Math'),
    (Ident: 'Floor'; UnitName: 'System.Math'),
    (Ident: 'RoundTo'; UnitName: 'System.Math'),
    (Ident: 'TList'; UnitName: 'System.Generics.Collections'),
    (Ident: 'TObjectList'; UnitName: 'System.Generics.Collections'),
    (Ident: 'TDictionary'; UnitName: 'System.Generics.Collections'),
    (Ident: 'TObjectDictionary'; UnitName: 'System.Generics.Collections'),
    (Ident: 'TStack'; UnitName: 'System.Generics.Collections'),
    (Ident: 'TQueue'; UnitName: 'System.Generics.Collections'),
    (Ident: 'TPair'; UnitName: 'System.Generics.Collections'),
    (Ident: 'TStopwatch'; UnitName: 'System.Diagnostics'),
    (Ident: 'TInterlocked'; UnitName: 'System.SyncObjs'),
    (Ident: 'TCriticalSection'; UnitName: 'System.SyncObjs'),
    (Ident: 'TEvent'; UnitName: 'System.SyncObjs'),
    (Ident: 'TMutex'; UnitName: 'System.SyncObjs'),
    (Ident: 'TPath'; UnitName: 'System.IOUtils'),
    (Ident: 'TFile'; UnitName: 'System.IOUtils'),
    (Ident: 'TDirectory'; UnitName: 'System.IOUtils'),
    (Ident: 'TJSONObject'; UnitName: 'System.JSON'),
    (Ident: 'TJSONArray'; UnitName: 'System.JSON'),
    (Ident: 'TJSONValue'; UnitName: 'System.JSON'),
    (Ident: 'TJSONPair'; UnitName: 'System.JSON'),
    (Ident: 'TNetHTTPClient'; UnitName: 'System.Net.HttpClientComponent'),
    (Ident: 'IHTTPResponse'; UnitName: 'System.Net.HttpClient'),
    (Ident: 'THTTPClient'; UnitName: 'System.Net.HttpClient'),
    (Ident: 'TRegEx'; UnitName: 'System.RegularExpressions'),
    (Ident: 'TRegistry'; UnitName: 'System.Win.Registry'),
    (Ident: 'TRegIniFile'; UnitName: 'System.Win.Registry'),
    (Ident: 'TIniFile'; UnitName: 'System.IniFiles'),
    (Ident: 'TMemIniFile'; UnitName: 'System.IniFiles'),
    (Ident: 'TTask'; UnitName: 'System.Threading'),
    (Ident: 'ITask'; UnitName: 'System.Threading'),
    (Ident: 'TParallel'; UnitName: 'System.Threading'),
    (Ident: 'TPoint'; UnitName: 'System.Types'),
    (Ident: 'TRect'; UnitName: 'System.Types'),
    (Ident: 'TSize'; UnitName: 'System.Types'),
    (Ident: 'TPointF'; UnitName: 'System.Types'),
    (Ident: 'TRectF'; UnitName: 'System.Types'),
    (Ident: 'TNetEncoding'; UnitName: 'System.NetEncoding'),
    (Ident: 'TDate'; UnitName: 'System.DateUtils'),
    (Ident: 'IncDay'; UnitName: 'System.DateUtils'),
    (Ident: 'DaysBetween'; UnitName: 'System.DateUtils'),
    (Ident: 'MillisecondsBetween'; UnitName: 'System.DateUtils'),
    (Ident: 'ShellExecute'; UnitName: 'Winapi.ShellAPI'),
    (Ident: 'OutputDebugString'; UnitName: 'Winapi.Windows'),
    (Ident: 'GetTickCount64'; UnitName: 'Winapi.Windows'),
    (Ident: 'HWND'; UnitName: 'Winapi.Windows'),
    (Ident: 'ShowMessage'; UnitName: 'Vcl.Dialogs'),
    (Ident: 'MessageDlg'; UnitName: 'Vcl.Dialogs'),
    (Ident: 'Clipboard'; UnitName: 'Vcl.Clipbrd'),
    (Ident: 'TColor'; UnitName: 'System.UITypes'),
    (Ident: 'TMsgDlgType'; UnitName: 'System.UITypes'),
    (Ident: 'TModalResult'; UnitName: 'System.UITypes'),
    (Ident: 'TCanvas'; UnitName: 'Vcl.Graphics'),
    (Ident: 'TBitmap'; UnitName: 'Vcl.Graphics'),
    (Ident: 'TPanel'; UnitName: 'Vcl.ExtCtrls'),
    (Ident: 'TTimer'; UnitName: 'Vcl.ExtCtrls'),
    (Ident: 'TButton'; UnitName: 'Vcl.StdCtrls'),
    (Ident: 'TLabel'; UnitName: 'Vcl.StdCtrls')
  );

  WARN_DIRECTIVE_MAP: array[0..8] of TWarnCodePair = (
    (Code: 'W1000'; Directive: 'SYMBOL_DEPRECATED'),
    (Code: 'W1002'; Directive: 'SYMBOL_PLATFORM'),
    (Code: 'W1035'; Directive: 'NO_RETVAL'),
    (Code: 'W1036'; Directive: 'USE_BEFORE_DEF'),
    (Code: 'W1044'; Directive: 'UNSAFE_TYPE'),
    (Code: 'W1047'; Directive: 'UNSAFE_CODE'),
    (Code: 'W1048'; Directive: 'UNSAFE_CAST'),
    (Code: 'W1057'; Directive: 'IMPLICIT_STRING_CAST'),
    (Code: 'W1058'; Directive: 'IMPLICIT_STRING_CAST_LOSS')
  );

var
  GLastUndo: TQuickFixUndoState;

function ExtractFirstQuoted(const AText: string): string;
var
  P1, P2: Integer;
begin
  Result := '';
  P1 := Pos('''', AText);
  if P1 <= 0 then
    Exit;
  P2 := Pos('''', AText, P1 + 1);
  if P2 > P1 + 1 then
    Result := Copy(AText, P1 + 1, P2 - P1 - 1);
end;

function LookupUnitForIdent(const AIdent: string; const AIsFMX: Boolean): string;
var
  I: Integer;
begin
  Result := '';
  for I := Low(IDENT_UNIT_MAP) to High(IDENT_UNIT_MAP) do
  begin
    if SameText(IDENT_UNIT_MAP[I].Ident, AIdent) then
    begin
      Result := IDENT_UNIT_MAP[I].UnitName;
      if AIsFMX and StartsText('Vcl.', Result) then
        Result := 'FMX.' + Copy(Result, 5, MaxInt);
      Exit;
    end;
  end;
end;

function LookupWarnDirective(const ACode: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := Low(WARN_DIRECTIVE_MAP) to High(WARN_DIRECTIVE_MAP) do
    if SameText(WARN_DIRECTIVE_MAP[I].Code, ACode) then
      Exit(WARN_DIRECTIVE_MAP[I].Directive);
end;

function ExtractDiagCode(const AText: string): string;
begin
  Result := '';
  if (Length(AText) >= 5) and CharInSet(UpCase(AText[1]), ['E', 'W', 'H', 'F']) and
     CharInSet(AText[2], ['0'..'9']) and CharInSet(AText[3], ['0'..'9']) and
     CharInSet(AText[4], ['0'..'9']) and CharInSet(AText[5], ['0'..'9']) then
    Result := UpperCase(Copy(AText, 1, 5));
end;

function MatchRuleForItem(const AItem: TErrorItem; out ARule: TQuickFixRule; out ADetail: string): Boolean;
var
  Code, Ident: string;
begin
  Result := False;
  ADetail := '';
  if not EnableQuickFix then
    Exit;

  Code := ExtractDiagCode(AItem.Text);

  if (qfrInsertSemicolon in QuickFixRules) and
     ((Code = 'E2029') or (Code = 'E2066') or Code.IsEmpty) and
     (ContainsText(AItem.Text, ''';'' expected') or ContainsText(AItem.Text, 'semicolon')) then
  begin
    ARule := qfrInsertSemicolon;
    if Code.IsEmpty then
      ADetail := 'E2029'
    else
      ADetail := Code;
    Exit(True);
  end;

  if Code.IsEmpty then
    Exit;

  if (qfrAddMissingUnit in QuickFixRules) and (Code = 'E2003') then
  begin
    Ident := ExtractFirstQuoted(AItem.Text);
    if (not Ident.IsEmpty) and (not LookupUnitForIdent(Ident, False).IsEmpty) then
    begin
      ARule := qfrAddMissingUnit;
      ADetail := Ident;
      Exit(True);
    end;
  end;

  if (qfrInitVariable in QuickFixRules) and (Code = 'W1036') then
  begin
    Ident := ExtractFirstQuoted(AItem.Text);
    if not Ident.IsEmpty then
    begin
      ARule := qfrInitVariable;
      ADetail := Ident;
      Exit(True);
    end;
  end;

  if (qfrRemoveUnusedVar in QuickFixRules) and (Code = 'H2164') then
  begin
    Ident := ExtractFirstQuoted(AItem.Text);
    if not Ident.IsEmpty then
    begin
      ARule := qfrRemoveUnusedVar;
      ADetail := Ident;
      Exit(True);
    end;
  end;

  if (qfrInsertSemicolon in QuickFixRules) and
     ((Code = 'E2029') or (Code = 'E2066')) and
     (ContainsText(AItem.Text, ''';'' expected') or ContainsText(AItem.Text, 'semicolon')) then
  begin
    ARule := qfrInsertSemicolon;
    ADetail := Code;
    Exit(True);
  end;

  if (qfrSuppressWarning in QuickFixRules) and
     ((Code[1] = 'W') or (Code[1] = 'H')) then
  begin
    ARule := qfrSuppressWarning;
    ADetail := Code;
    Exit(True);
  end;
end;

function HasQuickFixForItems(const AItems: TArray<TErrorItem>): Boolean;
var
  I: Integer;
  Rule: TQuickFixRule;
  Detail: string;
begin
  Result := False;
  if not EnableQuickFix then
    Exit;

  for I := Low(AItems) to High(AItems) do
    if MatchRuleForItem(AItems[I], Rule, Detail) then
      Exit(True);
end;

function FindBufferForFile(const AFileName: string): IOTAEditBuffer;
var
  EdServices: IOTAEditorServices;
  ModServices: IOTAModuleServices;
  ModIntf: IOTAModule;
  I: Integer;
  Editor: IOTAEditor;
begin
  Result := nil;
  if AFileName.IsEmpty then
    Exit;

  if Supports(BorlandIDEServices, IOTAEditorServices, EdServices) then
  begin
    if Assigned(EdServices.TopBuffer) and SameText(EdServices.TopBuffer.FileName, AFileName) then
      Exit(EdServices.TopBuffer);
  end;

  if Supports(BorlandIDEServices, IOTAModuleServices, ModServices) then
  begin
    ModIntf := ModServices.FindModule(AFileName);
    if Assigned(ModIntf) then
    begin
      for I := 0 to ModIntf.ModuleFileCount - 1 do
      begin
        Editor := ModIntf.ModuleFileEditors[I];
        if Supports(Editor, IOTAEditBuffer, Result) then
          Exit;
      end;
    end;
  end;
end;

function ReadBufferBytes(const ABuffer: IOTAEditBuffer): TBytes;
const
  CHUNK_SIZE = 32768;
  MAX_BYTES  = 8 * 1024 * 1024;
var
  Reader: IOTAEditReader;
  Mem: TBytesStream;
  Chunk: TBytes;
  Offset, BytesRead: Integer;
begin
  SetLength(Result, 0);
  if ABuffer = nil then
    Exit;

  Reader := ABuffer.CreateReader;
  if Reader = nil then
    Exit;

  Mem := TBytesStream.Create;
  try
    SetLength(Chunk, CHUNK_SIZE);
    Offset := 0;
    while Offset < MAX_BYTES do
    begin
      BytesRead := Reader.GetText(Offset, PAnsiChar(@Chunk[0]), CHUNK_SIZE);
      if BytesRead <= 0 then
        Break;
      Mem.WriteBuffer(Chunk[0], BytesRead);
      Inc(Offset, BytesRead);
      if BytesRead < CHUNK_SIZE then
        Break;
    end;
    Result := Copy(Mem.Bytes, 0, Mem.Size);
  finally
    Mem.Free;
  end;
end;

function BytesToLines(const ABytes: TBytes; out ALines: TStringList; out ALineBreak: string): Boolean;
var
  Enc: TEncoding;
  PreambleLen: Integer;
  Src: string;
begin
  ALines := nil;
  ALineBreak := #13#10;
  Result := False;
  if Length(ABytes) = 0 then
    Exit;

  Enc := nil;
  PreambleLen := TEncoding.GetBufferEncoding(ABytes, Enc, TEncoding.UTF8);
  try
    Src := Enc.GetString(ABytes, PreambleLen, Length(ABytes) - PreambleLen);
  except
    Src := TEncoding.Default.GetString(ABytes, 0, Length(ABytes));
  end;

  if Pos(#13#10, Src) > 0 then
    ALineBreak := #13#10
  else if Pos(#10, Src) > 0 then
    ALineBreak := #10;

  ALines := TStringList.Create;
  ALines.Text := Src;
  Result := ALines.Count > 0;
end;

function GetLineByteOffset(const ABytes: TBytes; const ALineNum: Integer): Integer;
var
  CurLine, I: Integer;
begin
  if ALineNum <= 1 then
    Exit(0);

  CurLine := 1;
  for I := 0 to High(ABytes) do
  begin
    if ABytes[I] = 10 then
    begin
      Inc(CurLine);
      if CurLine = ALineNum then
        Exit(I + 1);
    end;
  end;
  Result := Length(ABytes);
end;

function LeadingSpaces(const ALine: string): string;
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(ALine)) and CharInSet(ALine[I], [' ', #9]) do
    Inc(I);
  Result := Copy(ALine, 1, I - 1);
end;

function BuildAddUnitPlan(const ALines: TStringList; const ALineNum: Integer;
  const AIdent, ALineBreak: string): TQuickFixPlan;
var
  I, ImplLine, UsesStart, UsesEnd, SearchStart, SearchLimit: Integer;
  IsFMX, InInterface: Boolean;
  TargetUnit, LineTrim, NewLine: string;
begin
  Result := Default(TQuickFixPlan);
  IsFMX := False;
  ImplLine := -1;

  for I := 0 to ALines.Count - 1 do
  begin
    LineTrim := ALines[I].Trim.ToLower;
    if Pos('fmx.', LineTrim) > 0 then
      IsFMX := True;
    if (ImplLine < 0) and ((LineTrim = 'implementation') or StartsText('implementation ', LineTrim)) then
      ImplLine := I;
  end;

  TargetUnit := LookupUnitForIdent(AIdent, IsFMX);
  if TargetUnit.IsEmpty then
    Exit;

  InInterface := (ImplLine < 0) or ((ALineNum - 1) < ImplLine);
  if InInterface then
  begin
    SearchStart := 0;
    if ImplLine >= 0 then
      SearchLimit := ImplLine - 1
    else
      SearchLimit := ALines.Count - 1;
  end
  else
  begin
    SearchStart := ImplLine + 1;
    SearchLimit := ALines.Count - 1;
  end;

  UsesStart := -1;
  UsesEnd := -1;
  for I := SearchStart to SearchLimit do
  begin
    LineTrim := ALines[I].Trim.ToLower;
    if (LineTrim = 'uses') or StartsText('uses ', LineTrim) then
    begin
      UsesStart := I;
      Break;
    end;
    if StartsText('type', LineTrim) or StartsText('var', LineTrim) or
       StartsText('const', LineTrim) or StartsText('procedure ', LineTrim) or
       StartsText('function ', LineTrim) or StartsText('begin', LineTrim) then
      Break;
  end;

  if UsesStart >= 0 then
  begin
    for I := UsesStart to SearchLimit do
    begin
      if Pos(';', ALines[I]) > 0 then
      begin
        UsesEnd := I;
        Break;
      end;
    end;

    if UsesEnd >= 0 then
    begin
      for I := UsesStart to UsesEnd do
        if ContainsText(ALines[I], TargetUnit) then
          Exit; // Already in uses

      var SemiPos := Pos(';', ALines[UsesEnd]);
      NewLine := Copy(ALines[UsesEnd], 1, SemiPos - 1) + ', ' + TargetUnit + Copy(ALines[UsesEnd], SemiPos, MaxInt);

      Result.Valid := True;
      Result.Rule := qfrAddMissingUnit;
      Result.Title := Format('Add ''%s'' to uses', [TargetUnit]);
      Result.Reason := Format('E2003: ''%s'' is declared in %s', [AIdent, TargetUnit]);
      Result.TargetLine := UsesEnd + 1;
      Result.BeforeText := ALines[UsesEnd];
      Result.AfterText := NewLine;
      Result.InsertLine := UsesEnd + 1;
      Result.ReplaceLineCount := 1;
      Result.NewLinesText := NewLine + ALineBreak;
    end;
  end
  else if (not InInterface) and (ImplLine >= 0) then
  begin
    Result.Valid := True;
    Result.Rule := qfrAddMissingUnit;
    Result.Title := Format('Add ''uses %s;'' in implementation', [TargetUnit]);
    Result.Reason := Format('E2003: ''%s'' is declared in %s', [AIdent, TargetUnit]);
    Result.TargetLine := ImplLine + 2;
    Result.BeforeText := '(new uses clause after implementation)';
    Result.AfterText := 'uses ' + TargetUnit + ';';
    Result.InsertLine := ImplLine + 2;
    Result.ReplaceLineCount := 0;
    Result.NewLinesText := ALineBreak + 'uses' + ALineBreak + '  ' + TargetUnit + ';' + ALineBreak;
  end;
end;

function BuildInitVarPlan(const ALines: TStringList; const ALineNum: Integer;
  const AVarName, ALineBreak: string): TQuickFixPlan;
var
  I, BeginLine, VarLine: Integer;
  VarType, LineTrim, Indent, InitExpr, NewLine: string;
  ColonPos, SemiPos: Integer;
begin
  Result := Default(TQuickFixPlan);
  BeginLine := -1;
  VarLine := -1;

  for I := Min(ALineNum - 1, ALines.Count - 1) downto 0 do
  begin
    LineTrim := ALines[I].Trim.ToLower;
    if (BeginLine < 0) and ((LineTrim = 'begin') or StartsText('begin ', LineTrim)) then
      BeginLine := I
    else if (BeginLine >= 0) and (VarLine < 0) and
            (ContainsText(ALines[I], AVarName) and (Pos(':', ALines[I]) > 0)) then
    begin
      VarLine := I;
      Break;
    end
    else if StartsText('procedure ', LineTrim) or StartsText('function ', LineTrim) then
      Break;
  end;

  if (BeginLine < 0) or (VarLine < 0) then
    Exit;

  ColonPos := Pos(':', ALines[VarLine]);
  SemiPos := Pos(';', ALines[VarLine], ColonPos + 1);
  if (ColonPos <= 0) or (SemiPos <= ColonPos) then
    Exit;

  VarType := Trim(Copy(ALines[VarLine], ColonPos + 1, SemiPos - ColonPos - 1));
  if SameText(VarType, 'Integer') or SameText(VarType, 'Cardinal') or
     SameText(VarType, 'Int64') or SameText(VarType, 'Double') or
     SameText(VarType, 'Single') or SameText(VarType, 'Byte') or
     SameText(VarType, 'Word') or SameText(VarType, 'NativeInt') then
    InitExpr := AVarName + ' := 0;'
  else if SameText(VarType, 'Boolean') then
    InitExpr := AVarName + ' := False;'
  else if SameText(VarType, 'string') or SameText(VarType, 'AnsiString') then
    InitExpr := AVarName + ' := '''';'
  else if StartsText('T', VarType) and (not ContainsText(VarType, 'Rec')) then
    InitExpr := AVarName + ' := nil;'
  else
    InitExpr := Format('%s := Default(%s);', [AVarName, VarType]);

  Indent := LeadingSpaces(ALines[BeginLine]) + '  ';
  NewLine := Indent + InitExpr;

  Result.Valid := True;
  Result.Rule := qfrInitVariable;
  Result.Title := Format('Initialize ''%s''', [AVarName]);
  Result.Reason := Format('W1036: ''%s'' (%s) may be uninitialized', [AVarName, VarType]);
  Result.TargetLine := BeginLine + 2;
  Result.BeforeText := ALines[BeginLine];
  Result.AfterText := ALines[BeginLine] + sLineBreak + NewLine;
  Result.InsertLine := BeginLine + 2;
  Result.ReplaceLineCount := 0;
  Result.NewLinesText := NewLine + ALineBreak;
end;

function BuildRemoveUnusedVarPlan(const ALines: TStringList; const ALineNum: Integer;
  const AVarName, ALineBreak: string): TQuickFixPlan;
var
  Idx: Integer;
  LineText, BeforeColon, AfterColon, NewDecls: string;
  ColonPos, VarPos: Integer;
  Parts: TArray<string>;
  Kept: TStringList;
  I: Integer;
begin
  Result := Default(TQuickFixPlan);
  Idx := ALineNum - 1;
  if (Idx < 0) or (Idx >= ALines.Count) then
    Exit;

  LineText := ALines[Idx];
  ColonPos := Pos(':', LineText);
  if ColonPos <= 0 then
    Exit;

  BeforeColon := Copy(LineText, 1, ColonPos - 1);
  AfterColon := Copy(LineText, ColonPos, MaxInt);
  Parts := BeforeColon.Split([',']);

  Kept := TStringList.Create;
  try
    for I := Low(Parts) to High(Parts) do
    begin
      if not SameText(Trim(Parts[I]), AVarName) then
        Kept.Add(Trim(Parts[I]));
    end;

    if Kept.Count = Length(Parts) then
      Exit; // Variable name not matched cleanly on this line

    Result.Valid := True;
    Result.Rule := qfrRemoveUnusedVar;
    Result.Title := Format('Remove unused variable ''%s''', [AVarName]);
    Result.Reason := Format('H2164: ''%s'' is declared but never used', [AVarName]);
    Result.TargetLine := ALineNum;
    Result.BeforeText := LineText;
    Result.InsertLine := ALineNum;
    Result.ReplaceLineCount := 1;

    if Kept.Count = 0 then
    begin
      Result.AfterText := '(line removed)';
      Result.NewLinesText := '';
    end
    else
    begin
      NewDecls := '';
      for I := 0 to Kept.Count - 1 do
      begin
        if I > 0 then
          NewDecls := NewDecls + ', ';
        NewDecls := NewDecls + Kept[I];
      end;
      Result.AfterText := LeadingSpaces(LineText) + NewDecls + AfterColon;
      Result.NewLinesText := Result.AfterText + ALineBreak;
    end;
  finally
    Kept.Free;
  end;
  VarPos := 0;
  if VarPos > 0 then; // silence hint if any
end;

function FindTrailingCommentPos(const ALine: string): Integer;
var
  I: Integer;
  InStr: Boolean;
begin
  Result := 0;
  InStr := False;
  I := 1;
  while I <= Length(ALine) do
  begin
    if ALine[I] = '''' then
      InStr := not InStr
    else if (not InStr) and (ALine[I] = '/') and (I < Length(ALine)) and (ALine[I + 1] = '/') then
      Exit(I);
    Inc(I);
  end;
end;

function BuildInsertSemicolonPlan(const ALines: TStringList; const ALineNum: Integer;
  const ALineBreak: string): TQuickFixPlan;
var
  TargetIdx, CommentPos: Integer;
  LineText, CodePart, CommentPart, CodeTrimmed, NewLine: string;
begin
  Result := Default(TQuickFixPlan);
  TargetIdx := ALineNum - 2;

  // Skip blank lines or full-line comments to find the preceding code line
  while TargetIdx >= 0 do
  begin
    LineText := ALines[TargetIdx].Trim;
    if (not LineText.IsEmpty) and (not StartsText('//', LineText)) then
      Break;
    Dec(TargetIdx);
  end;

  if (TargetIdx < 0) or (TargetIdx >= ALines.Count) then
    Exit;

  LineText := ALines[TargetIdx];
  CommentPos := FindTrailingCommentPos(LineText);
  if CommentPos > 0 then
  begin
    CodePart := Copy(LineText, 1, CommentPos - 1);
    CommentPart := Copy(LineText, CommentPos, MaxInt);
  end
  else
  begin
    CodePart := LineText;
    CommentPart := '';
  end;

  CodeTrimmed := CodePart.TrimRight;
  if CodeTrimmed.IsEmpty or CodeTrimmed.EndsWith(';') or
     EndsText('begin', CodeTrimmed) or EndsText('then', CodeTrimmed) or
     EndsText('else', CodeTrimmed) or EndsText('do', CodeTrimmed) or
     EndsText('try', CodeTrimmed) or EndsText('except', CodeTrimmed) or
     EndsText('finally', CodeTrimmed) or EndsText('repeat', CodeTrimmed) or
     SameText(CodeTrimmed.Trim, 'var') or SameText(CodeTrimmed.Trim, 'type') or
     SameText(CodeTrimmed.Trim, 'const') then
    Exit;

  if CommentPos > 0 then
    NewLine := CodeTrimmed + ';' + Copy(CodePart, Length(CodeTrimmed) + 1, MaxInt) + CommentPart
  else
    NewLine := CodeTrimmed + ';';

  Result.Valid := True;
  Result.Rule := qfrInsertSemicolon;
  Result.Title := 'Insert missing '';''';
  Result.Reason := Format('Missing semicolon at end of Line %d', [TargetIdx + 1]);
  Result.TargetLine := TargetIdx + 1;
  Result.BeforeText := LineText;
  Result.AfterText := NewLine;
  Result.InsertLine := TargetIdx + 1;
  Result.ReplaceLineCount := 1;
  Result.NewLinesText := NewLine + ALineBreak;
end;

function BuildSuppressWarningPlan(const ALines: TStringList; const ALineNum: Integer;
  const ACode, ALineBreak: string): TQuickFixPlan;
var
  Idx: Integer;
  LineText, Indent, Directive, OnDir, OffDir: string;
begin
  Result := Default(TQuickFixPlan);
  Idx := ALineNum - 1;
  if (Idx < 0) or (Idx >= ALines.Count) then
    Exit;

  LineText := ALines[Idx];
  Indent := LeadingSpaces(LineText);
  Directive := LookupWarnDirective(ACode);

  if not Directive.IsEmpty then
  begin
    OffDir := Indent + Format('{$WARN %s OFF}', [Directive]);
    OnDir := Indent + Format('{$WARN %s ON}', [Directive]);
  end
  else if StartsText('H', ACode) then
  begin
    OffDir := Indent + '{$HINTS OFF}';
    OnDir := Indent + '{$HINTS ON}';
  end
  else
  begin
    OffDir := Indent + '{$WARNINGS OFF}';
    OnDir := Indent + '{$WARNINGS ON}';
  end;

  Result.Valid := True;
  Result.Rule := qfrSuppressWarning;
  Result.Title := Format('Suppress %s on this line', [ACode]);
  Result.Reason := Format('Wrap Line %d with compiler directive', [ALineNum]);
  Result.TargetLine := ALineNum;
  Result.BeforeText := LineText;
  Result.AfterText := OffDir + sLineBreak + LineText + sLineBreak + OnDir;
  Result.InsertLine := ALineNum;
  Result.ReplaceLineCount := 1;
  Result.NewLinesText := OffDir + ALineBreak + LineText + ALineBreak + OnDir + ALineBreak;
end;

function BuildQuickFixPlan(const AFileName: string; const ALineNum: Integer;
  const AItems: TArray<TErrorItem>): TQuickFixPlan;
var
  Buffer: IOTAEditBuffer;
  Bytes: TBytes;
  Lines: TStringList;
  LineBreak, Detail: string;
  Rule: TQuickFixRule;
  I: Integer;
begin
  Result := Default(TQuickFixPlan);
  if (not EnableQuickFix) or (ALineNum <= 0) or (Length(AItems) = 0) then
    Exit;

  Buffer := FindBufferForFile(AFileName);
  if Buffer = nil then
    Exit;

  Bytes := ReadBufferBytes(Buffer);
  if not BytesToLines(Bytes, Lines, LineBreak) then
    Exit;

  try
    for I := Low(AItems) to High(AItems) do
    begin
      if MatchRuleForItem(AItems[I], Rule, Detail) then
      begin
        case Rule of
          qfrAddMissingUnit:
            Result := BuildAddUnitPlan(Lines, ALineNum, Detail, LineBreak);
          qfrInitVariable:
            Result := BuildInitVarPlan(Lines, ALineNum, Detail, LineBreak);
          qfrRemoveUnusedVar:
            Result := BuildRemoveUnusedVarPlan(Lines, ALineNum, Detail, LineBreak);
          qfrInsertSemicolon:
            Result := BuildInsertSemicolonPlan(Lines, ALineNum, LineBreak);
          qfrSuppressWarning:
            Result := BuildSuppressWarningPlan(Lines, ALineNum, Detail, LineBreak);
        end;
        if Result.Valid then
        begin
          Result.FileName := Buffer.FileName;
          Exit;
        end;
      end;
    end;
  finally
    Lines.Free;
  end;
end;

function ApplyQuickFixPlan(const APlan: TQuickFixPlan; out AErrorMsg: string): Boolean;
var
  Buffer: IOTAEditBuffer;
  Bytes: TBytes;
  StartOffset, EndOffset: Integer;
  Writer: IOTAEditWriter;
  OrigBytes: UTF8String;
  NewUtf8: UTF8String;
begin
  Result := False;
  AErrorMsg := '';

  if not APlan.Valid then
  begin
    AErrorMsg := 'Invalid quick fix plan.';
    Exit;
  end;

  Buffer := FindBufferForFile(APlan.FileName);
  if Buffer = nil then
  begin
    AErrorMsg := 'Editor buffer not found.';
    Exit;
  end;

  if Buffer.IsReadOnly then
  begin
    AErrorMsg := 'File is read-only.';
    Exit;
  end;

  Bytes := ReadBufferBytes(Buffer);
  StartOffset := GetLineByteOffset(Bytes, APlan.InsertLine);
  if APlan.ReplaceLineCount > 0 then
    EndOffset := GetLineByteOffset(Bytes, APlan.InsertLine + APlan.ReplaceLineCount)
  else
    EndOffset := StartOffset;

  if EndOffset > StartOffset then
  begin
    SetLength(OrigBytes, EndOffset - StartOffset);
    Move(Bytes[StartOffset], OrigBytes[1], EndOffset - StartOffset);
  end
  else
    OrigBytes := '';

  NewUtf8 := UTF8Encode(APlan.NewLinesText);

  Writer := Buffer.CreateUndoableWriter;
  if Writer = nil then
  begin
    AErrorMsg := 'Unable to acquire undoable editor writer.';
    Exit;
  end;

  try
    Writer.CopyTo(StartOffset);
    if EndOffset > StartOffset then
      Writer.DeleteTo(EndOffset);
    if Length(NewUtf8) > 0 then
      Writer.Insert(PAnsiChar(NewUtf8));
  finally
    Writer := nil;
  end;

  GLastUndo.Active := True;
  GLastUndo.FileName := Buffer.FileName;
  GLastUndo.InsertLine := APlan.InsertLine;
  GLastUndo.OriginalUtf8 := OrigBytes;
  GLastUndo.AppliedUtf8 := NewUtf8;
  Result := True;
end;

function CanUndoLastQuickFix(const AFileName: string): Boolean;
begin
  Result := GLastUndo.Active and SameText(GLastUndo.FileName, AFileName);
end;

function UndoLastQuickFix(const AFileName: string; out AErrorMsg: string): Boolean;
var
  Buffer: IOTAEditBuffer;
  Bytes: TBytes;
  StartOffset, AppliedLen: Integer;
  CurrentSlice: UTF8String;
  Writer: IOTAEditWriter;
begin
  Result := False;
  AErrorMsg := '';

  if not CanUndoLastQuickFix(AFileName) then
  begin
    AErrorMsg := 'Nothing to undo.';
    Exit;
  end;

  Buffer := FindBufferForFile(GLastUndo.FileName);
  if Buffer = nil then
  begin
    AErrorMsg := 'Editor buffer not found.';
    Exit;
  end;

  Bytes := ReadBufferBytes(Buffer);
  StartOffset := GetLineByteOffset(Bytes, GLastUndo.InsertLine);
  AppliedLen := Length(GLastUndo.AppliedUtf8);

  if StartOffset + AppliedLen > Length(Bytes) then
  begin
    AErrorMsg := 'Code changed since fix; use Ctrl+Z.';
    GLastUndo.Active := False;
    Exit;
  end;

  SetLength(CurrentSlice, AppliedLen);
  if AppliedLen > 0 then
    Move(Bytes[StartOffset], CurrentSlice[1], AppliedLen);

  if CurrentSlice <> GLastUndo.AppliedUtf8 then
  begin
    AErrorMsg := 'Code changed since fix; use Ctrl+Z.';
    GLastUndo.Active := False;
    Exit;
  end;

  Writer := Buffer.CreateUndoableWriter;
  if Writer = nil then
  begin
    AErrorMsg := 'Unable to acquire undoable editor writer.';
    Exit;
  end;

  try
    Writer.CopyTo(StartOffset);
    if AppliedLen > 0 then
      Writer.DeleteTo(StartOffset + AppliedLen);
    if Length(GLastUndo.OriginalUtf8) > 0 then
      Writer.Insert(PAnsiChar(GLastUndo.OriginalUtf8));
  finally
    Writer := nil;
  end;

  GLastUndo.Active := False;
  Result := True;
end;

procedure ClearQuickFixUndo;
begin
  GLastUndo := Default(TQuickFixUndoState);
end;

end.
