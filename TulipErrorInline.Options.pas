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

unit TulipErrorInline.Options;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes,
  System.SyncObjs, System.Win.Registry, System.Math, ToolsAPI,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.NumberBox,
  Tulip.FluentMotion.VCL,
  TulipErrorInline.common;

type
  IFrameLifeToken = interface
    ['{D7E8A5B1-3F42-4B9E-8C1A-9F2D4E6C1A01}']
    function IsAlive: Boolean;
    procedure Invalidate;
  end;

  TTulipErrorInlineFrame = class(TFrame)
    GroupBox1: TGroupBox;
    cbxErrorFontColor: TColorBox;
    cbErrorEnabled: TCheckBox;
    cbxWarningFontColor: TColorBox;
    cbWarningEnabled: TCheckBox;
    cbxHintFontColor: TColorBox;
    cbHintEnabled: TCheckBox;
    cbErrorAlign: TComboBox;
    edtUpdateInterval: TNumberBox;
    Label5: TLabel;
    Label6: TLabel;
    edtIndent: TNumberBox;
    GroupBox4: TGroupBox;
    GroupBox5: TGroupBox;
    grpInteraction: TGroupBox;
    lblClickAction: TLabel;
    cbxClickAction: TComboBox;
    lblAIOutput: TLabel;
    cbxAIOutput: TComboBox;
    cbShowHoverButtons: TCheckBox;
    cbCompactMultiErrors: TCheckBox;
    cbShowErrorPopover: TCheckBox;
    cbShowBorder: TCheckBox;
    cbEnableAnimations: TCheckBox;
    cbEnableTokenEffect: TCheckBox;
    grpPreview: TGroupBox;
    pnlPreviewBadge: TPanel;
    grpQuickFix: TGroupBox;
    cbEnableQuickFix: TCheckBox;
    cbQuickFixConfirm: TCheckBox;
    cbRuleAddUnit: TCheckBox;
    cbRuleInitVar: TCheckBox;
    cbRuleRemoveUnused: TCheckBox;
    cbRuleInsertSemi: TCheckBox;
    cbRuleSuppressWarn: TCheckBox;
    procedure OnColorOrStateChanged(Sender: TObject);
    procedure OnLayoutChanged(Sender: TObject);
    procedure OnQuickFixMasterToggle(Sender: TObject);
    procedure OnPreviewBadgeClick(Sender: TObject);
  private
    FPreviewSeverity: Integer;
    FIsInitializing: Boolean;
    FIsDestroying: Boolean;
    FPreviewToken: Integer;
    FLifeToken: IFrameLifeToken;
    procedure UpdatePreview(const AAnimate: Boolean);
  public
    destructor Destroy; override;
    procedure StopAllAnimations;
    procedure SaveSettings;
    procedure LoadSettings;
  end;

  TTulipErrorInlineAddInOptions = class(TInterfacedObject, INTAAddInOptions)
  private
    FFrame: TTulipErrorInlineFrame;
  public
    function GetArea: string;
    function GetCaption: string;
    function GetFrameClass: TCustomFrameClass;
    procedure FrameCreated(AFrame: TCustomFrame);
    procedure DialogClosed(Accepted: Boolean);
    function ValidateContents: Boolean;
    function GetHelpContext: Integer;
    function IncludeInIDEInsight: Boolean;
  end;

var
  ErrorInlineOptionsIndex: INTAAddInOptions = nil;

procedure Register;
procedure UnRegister;

implementation

{$R *.dfm}

uses TulipErrorInline.consts;

type
  TFrameLifeToken = class(TInterfacedObject, IFrameLifeToken)
  private
    FAlive: Integer;
  public
    constructor Create;
    function IsAlive: Boolean;
    procedure Invalidate;
  end;

{ TFrameLifeToken }

constructor TFrameLifeToken.Create;
begin
  inherited Create;
  FAlive := 1;
end;

function TFrameLifeToken.IsAlive: Boolean;
begin
  Result := TInterlocked.CompareExchange(FAlive, 0, 0) <> 0;
end;

procedure TFrameLifeToken.Invalidate;
begin
  TInterlocked.Exchange(FAlive, 0);
end;

{ TTulipErrorInlineFrame }

procedure TTulipErrorInlineFrame.LoadSettings;
begin
  TulipErrorInline.common.LoadSettings;
end;

destructor TTulipErrorInlineFrame.Destroy;
begin
  FIsDestroying := True;
  if Assigned(FLifeToken) then
  begin
    FLifeToken.Invalidate;
    FLifeToken := nil;
  end;
  StopAllAnimations;
  inherited Destroy;
end;

procedure TTulipErrorInlineFrame.StopAllAnimations;
begin
  Inc(FPreviewToken);
  try
    if Assigned(pnlPreviewBadge) then pnlPreviewBadge.StopMotion;
    if Assigned(edtUpdateInterval) then edtUpdateInterval.StopMotion;
    if Assigned(edtIndent) then edtIndent.StopMotion;
  except
    on E: Exception do
      OutputDebugString(PChar('TulipErrorInline.StopAllAnimations: ' + E.Message));
  end;
end;

procedure TTulipErrorInlineFrame.OnColorOrStateChanged(Sender: TObject);
begin
  if FIsInitializing then
    Exit;

  if (Sender = cbxErrorFontColor) or (Sender = cbErrorEnabled) then
    FPreviewSeverity := 1
  else if (Sender = cbxWarningFontColor) or (Sender = cbWarningEnabled) then
    FPreviewSeverity := 2
  else if (Sender = cbxHintFontColor) or (Sender = cbHintEnabled) then
    FPreviewSeverity := 3;

  cbxErrorFontColor.Enabled := cbErrorEnabled.Checked;
  cbxWarningFontColor.Enabled := cbWarningEnabled.Checked;
  cbxHintFontColor.Enabled := cbHintEnabled.Checked;

  UpdatePreview(True);
end;

procedure TTulipErrorInlineFrame.OnLayoutChanged(Sender: TObject);
begin
  if FIsInitializing then
    Exit;

  UpdatePreview(True);
end;

procedure TTulipErrorInlineFrame.OnQuickFixMasterToggle(Sender: TObject);
var
  MasterOn: Boolean;
begin
  MasterOn := cbEnableQuickFix.Checked;
  cbQuickFixConfirm.Enabled := MasterOn;
  cbRuleAddUnit.Enabled := MasterOn;
  cbRuleInitVar.Enabled := MasterOn;
  cbRuleRemoveUnused.Enabled := MasterOn;
  cbRuleInsertSemi.Enabled := MasterOn;
  cbRuleSuppressWarn.Enabled := MasterOn;
end;

procedure TTulipErrorInlineFrame.OnPreviewBadgeClick(Sender: TObject);
var
  PrevCaption: string;
  PrevFontColor, PrevBgColor, GreenBg: TColor;
  Token: Integer;
  LifeToken: IFrameLifeToken;
begin
  if FIsDestroying or (not Assigned(pnlPreviewBadge)) or (not Assigned(cbxClickAction)) then
    Exit;

  if cbxClickAction.ItemIndex = Ord(caNone) then
    Exit;

  // Guard against rapid double/triple clicks capturing mid-animation state
  pnlPreviewBadge.StopMotion;
  UpdatePreview(False);
  Inc(FPreviewToken);
  Token := FPreviewToken;
  if not Assigned(FLifeToken) then
    FLifeToken := TFrameLifeToken.Create;
  LifeToken := FLifeToken;

  PrevCaption := pnlPreviewBadge.Caption;
  PrevFontColor := pnlPreviewBadge.Font.Color;
  PrevBgColor := pnlPreviewBadge.Color;
  GreenBg := TFluentColorHelper.Lerp(Color, $005B9E2E, 0.18);

  case TErrorClickAction(cbxClickAction.ItemIndex) of
    caCopy:         pnlPreviewBadge.Caption := '  '#$2713' Copied  ';
    caAskIDEAI:     pnlPreviewBadge.Caption := '  Asking AI...  ';
    caJumpToColumn: pnlPreviewBadge.Caption := '  '#$2192' Jumped to Col 12  ';
    caSearchOnline: pnlPreviewBadge.Caption := '  '#$2197' Searching Online...  ';
  end;
  pnlPreviewBadge.Font.Color := EnsureReadableContrast($005B9E2E, GreenBg, 4.5);

  try
    pnlPreviewBadge.Motion
      .ColorTo(GreenBg, 140)
      .WithEase(TFluentEase.OutCubic)
      .&Then
      .Wait(550)
      .&Then
      .ColorTo(PrevBgColor, 200)
      .WithEase(TFluentEase.OutCubic)
      .OnComplete(procedure
        begin
          if LifeToken.IsAlive and (not FIsDestroying) and (Token = FPreviewToken) and Assigned(pnlPreviewBadge) then
          begin
            pnlPreviewBadge.Caption := PrevCaption;
            pnlPreviewBadge.Font.Color := PrevFontColor;
          end;
        end)
      .Start;
  except
    pnlPreviewBadge.Caption := PrevCaption;
    pnlPreviewBadge.Font.Color := PrevFontColor;
    pnlPreviewBadge.Color := PrevBgColor;
  end;
end;

procedure TTulipErrorInlineFrame.UpdatePreview(const AAnimate: Boolean);
var
  TextColor, BgColor, BaseBg: TColor;
  SampleText: string;
  IsEnabled: Boolean;
  TargetX, IndentPreview, MaxX: Integer;
begin
  if not Assigned(pnlPreviewBadge) or not Assigned(grpPreview) then
    Exit;

  case FPreviewSeverity of
    2:
      begin
        TextColor := cbxWarningFontColor.Selected;
        IsEnabled := cbWarningEnabled.Checked;
        SampleText := 'W1036 Variable might not be initialized';
      end;
    3:
      begin
        TextColor := cbxHintFontColor.Selected;
        IsEnabled := cbHintEnabled.Checked;
        SampleText := 'H2077 Value assigned is never used';
      end;
  else
    begin
      TextColor := cbxErrorFontColor.Selected;
      IsEnabled := cbErrorEnabled.Checked;
      SampleText := 'E2003 Undeclared identifier: ''Tulip''';
    end;
  end;

  BaseBg := Color;
  if IsEnabled then
  begin
    BgColor := TFluentColorHelper.Lerp(BaseBg, TextColor, 0.16);
    pnlPreviewBadge.Font.Color := EnsureReadableContrast(TextColor, BgColor, 4.5);
    pnlPreviewBadge.Caption := '  ' + SampleText + '  ';
  end
  else
  begin
    BgColor := clBtnFace;
    pnlPreviewBadge.Font.Color := clGrayText;
    pnlPreviewBadge.Caption := '  (Disabled)  ';
  end;

  if cbShowBorder.Checked then
    pnlPreviewBadge.BorderStyle := bsSingle
  else
    pnlPreviewBadge.BorderStyle := bsNone;

  // Map indent (0..500) proportionally inside preview group width
  IndentPreview := EnsureRange(Round(edtIndent.Value * 0.25), 8, 110);
  MaxX := Max(12, grpPreview.ClientWidth - pnlPreviewBadge.Width - 12);

  if cbErrorAlign.ItemIndex = Ord(eaRight) then
    TargetX := EnsureRange(grpPreview.ClientWidth - pnlPreviewBadge.Width - IndentPreview, 12, MaxX)
  else
    TargetX := EnsureRange(IndentPreview, 12, MaxX);

  if not AAnimate then
  begin
    pnlPreviewBadge.Color := BgColor;
    pnlPreviewBadge.Left := TargetX;
    Exit;
  end;

  try
    pnlPreviewBadge.Motion
      .ColorTo(BgColor, 180)
      .MoveTo(TargetX, pnlPreviewBadge.Top, 180)
      .WithEase(TFluentEase.OutCubic)
      .Start;
  except
    pnlPreviewBadge.Color := BgColor;
    pnlPreviewBadge.Left := TargetX;
  end;
end;

procedure TTulipErrorInlineFrame.SaveSettings;
var
  Reg: TRegistry;
  RulesMask: Integer;
  R: TQuickFixRule;
begin
  try
    Reg := TRegistry.Create(KEY_WRITE);
    try
      Reg.RootKey := HKEY_CURRENT_USER;
      if Reg.OpenKey(REG_KEY, True) then
      begin
        try
          ErrorInfo.Color := cbxErrorFontColor.Selected;
          Reg.WriteInteger(FONT_COLOR_ERROR, Integer(ErrorInfo.Color));

          ErrorInfo.Enabled := cbErrorEnabled.Checked;
          Reg.WriteBool(ENABLED_ERROR, ErrorInfo.Enabled);

          WarningInfo.Color := cbxWarningFontColor.Selected;
          Reg.WriteInteger(FONT_COLOR_WARNING, Integer(WarningInfo.Color));

          WarningInfo.Enabled := cbWarningEnabled.Checked;
          Reg.WriteBool(ENABLED_WARNING, WarningInfo.Enabled);

          HintInfo.Color := cbxHintFontColor.Selected;
          Reg.WriteInteger(FONT_COLOR_HINT, Integer(HintInfo.Color));

          HintInfo.Enabled := cbHintEnabled.Checked;
          Reg.WriteBool(ENABLED_HINT, HintInfo.Enabled);

          UpdateInterval := EnsureRange(Trunc(edtUpdateInterval.Value), 100, 60000);
          Reg.WriteInteger(UPDATE_INTERVAL, UpdateInterval);

          if (cbErrorAlign.ItemIndex >= Ord(Low(TErrorMessageAlign))) and
             (cbErrorAlign.ItemIndex <= Ord(High(TErrorMessageAlign))) then
            ErrorAlign := TErrorMessageAlign(cbErrorAlign.ItemIndex)
          else
            ErrorAlign := eaLeft;
          Reg.WriteInteger(ERROR_ALIGN, Ord(ErrorAlign));

          ErrorIndent := EnsureRange(Trunc(edtIndent.Value), 0, 500);
          Reg.WriteInteger(ERROR_INDENT, ErrorIndent);

          if (cbxClickAction.ItemIndex >= Ord(Low(TErrorClickAction))) and
             (cbxClickAction.ItemIndex <= Ord(High(TErrorClickAction))) then
            ErrorClickAction := TErrorClickAction(cbxClickAction.ItemIndex)
          else
            ErrorClickAction := caCopy;
          Reg.WriteInteger(CLICK_ACTION, Ord(ErrorClickAction));

          ShowHoverButtons := cbShowHoverButtons.Checked;
          Reg.WriteBool(SHOW_HOVER_BUTTONS, ShowHoverButtons);

          CompactMultiErrors := cbCompactMultiErrors.Checked;
          Reg.WriteBool(COMPACT_MULTI_ERRORS, CompactMultiErrors);

          ShowErrorPopover := cbShowErrorPopover.Checked;
          Reg.WriteBool(SHOW_ERROR_POPOVER, ShowErrorPopover);

          ShowBorder := cbShowBorder.Checked;
          Reg.WriteBool(SHOW_BORDER, ShowBorder);

          EnableAnimations := cbEnableAnimations.Checked;
          Reg.WriteBool(ENABLE_ANIMATIONS, EnableAnimations);

          EnableTokenEffect := cbEnableTokenEffect.Checked;
          Reg.WriteBool(ENABLE_TOKEN_EFFECT, EnableTokenEffect);

          EnableQuickFix := cbEnableQuickFix.Checked;
          Reg.WriteBool(ENABLE_QUICK_FIX, EnableQuickFix);

          QuickFixConfirmBeforeApply := cbQuickFixConfirm.Checked;
          Reg.WriteBool(QUICK_FIX_CONFIRM, QuickFixConfirmBeforeApply);

          QuickFixRules := [];
          if cbRuleAddUnit.Checked then Include(QuickFixRules, qfrAddMissingUnit);
          if cbRuleInitVar.Checked then Include(QuickFixRules, qfrInitVariable);
          if cbRuleRemoveUnused.Checked then Include(QuickFixRules, qfrRemoveUnusedVar);
          if cbRuleInsertSemi.Checked then Include(QuickFixRules, qfrInsertSemicolon);
          if cbRuleSuppressWarn.Checked then Include(QuickFixRules, qfrSuppressWarning);

          RulesMask := 0;
          for R := Low(TQuickFixRule) to High(TQuickFixRule) do
            if R in QuickFixRules then
              RulesMask := RulesMask or (1 shl Ord(R));
          Reg.WriteInteger(QUICK_FIX_RULES, RulesMask);

          if (cbxAIOutput.ItemIndex >= Ord(Low(TAIOutputTarget))) and
             (cbxAIOutput.ItemIndex <= Ord(High(TAIOutputTarget))) then
            AIOutputTarget := TAIOutputTarget(cbxAIOutput.ItemIndex)
          else
            AIOutputTarget := aoBoth;
          Reg.WriteInteger(AI_OUTPUT_TARGET, Ord(AIOutputTarget));
        finally
          Reg.CloseKey;
        end;
      end
      else
        OutputDebugString(PChar('TulipErrorInline.SaveSettings: Failed to open registry key for writing.'));
    finally
      Reg.Free;
    end;
  except
    on E: Exception do
      OutputDebugString(PChar('TulipErrorInline.SaveSettings error: ' + E.Message));
  end;
end;

{ TTulipErrorInlineAddInOptions }

procedure TTulipErrorInlineAddInOptions.DialogClosed(Accepted: Boolean);
begin
  // Critical fix: prevent Access Violation if user clicked OK without viewing the frame
  if Assigned(FFrame) then
  begin
    FFrame.StopAllAnimations;
    if Accepted then
    begin
      try
        FFrame.SaveSettings;
        RepaintAllEditors;
      except
        // Guard against any unexpected failure during settings persistence
      end;
    end;
  end;
  FFrame := nil;
end;

procedure TTulipErrorInlineAddInOptions.FrameCreated(AFrame: TCustomFrame);
begin
  if AFrame is TTulipErrorInlineFrame then
  begin
    FFrame := TTulipErrorInlineFrame(AFrame);
    if not Assigned(FFrame.FLifeToken) then
      FFrame.FLifeToken := TFrameLifeToken.Create;
    FFrame.FPreviewSeverity := 1;
    FFrame.FIsInitializing := True;
    try
      FFrame.LoadSettings;

      FFrame.cbxErrorFontColor.Selected := ErrorInfo.Color;
      FFrame.cbErrorEnabled.Checked := ErrorInfo.Enabled;
      FFrame.cbxErrorFontColor.Enabled := ErrorInfo.Enabled;

      FFrame.cbxWarningFontColor.Selected := WarningInfo.Color;
      FFrame.cbWarningEnabled.Checked := WarningInfo.Enabled;
      FFrame.cbxWarningFontColor.Enabled := WarningInfo.Enabled;

      FFrame.cbxHintFontColor.Selected := HintInfo.Color;
      FFrame.cbHintEnabled.Checked := HintInfo.Enabled;
      FFrame.cbxHintFontColor.Enabled := HintInfo.Enabled;

      FFrame.edtUpdateInterval.Value := UpdateInterval;
      FFrame.edtIndent.Value := ErrorIndent;
      FFrame.cbErrorAlign.ItemIndex := Ord(ErrorAlign);

      FFrame.cbxClickAction.ItemIndex := Ord(ErrorClickAction);
      FFrame.cbxAIOutput.ItemIndex := Ord(AIOutputTarget);
      FFrame.cbShowHoverButtons.Checked := ShowHoverButtons;
      FFrame.cbCompactMultiErrors.Checked := CompactMultiErrors;
      FFrame.cbShowErrorPopover.Checked := ShowErrorPopover;
      FFrame.cbShowBorder.Checked := ShowBorder;
      FFrame.cbEnableAnimations.Checked := EnableAnimations;
      FFrame.cbEnableTokenEffect.Checked := EnableTokenEffect;

      FFrame.cbEnableQuickFix.Checked := EnableQuickFix;
      FFrame.cbQuickFixConfirm.Checked := QuickFixConfirmBeforeApply;
      FFrame.cbRuleAddUnit.Checked := qfrAddMissingUnit in QuickFixRules;
      FFrame.cbRuleInitVar.Checked := qfrInitVariable in QuickFixRules;
      FFrame.cbRuleRemoveUnused.Checked := qfrRemoveUnusedVar in QuickFixRules;
      FFrame.cbRuleInsertSemi.Checked := qfrInsertSemicolon in QuickFixRules;
      FFrame.cbRuleSuppressWarn.Checked := qfrSuppressWarning in QuickFixRules;
      FFrame.OnQuickFixMasterToggle(nil);
    except
      // Keep UI responsive even if loading properties fails
    end;
    FFrame.FIsInitializing := False;

    FFrame.UpdatePreview(False);
  end;
end;

function TTulipErrorInlineAddInOptions.GetArea: string;
begin
  Result := '';
end;

function TTulipErrorInlineAddInOptions.GetCaption: string;
begin
  Result := 'Tulip Error Inline';
end;

function TTulipErrorInlineAddInOptions.GetFrameClass: TCustomFrameClass;
begin
  Result := TTulipErrorInlineFrame;
end;

function TTulipErrorInlineAddInOptions.GetHelpContext: Integer;
begin
  Result := 0;
end;

function TTulipErrorInlineAddInOptions.IncludeInIDEInsight: Boolean;
begin
  Result := True;
end;

function TTulipErrorInlineAddInOptions.ValidateContents: Boolean;
begin
  Result := True;
  if not Assigned(FFrame) then
    Exit;

  if (FFrame.edtUpdateInterval.Value < 100) or (FFrame.edtUpdateInterval.Value > 60000) then
  begin
    FFrame.edtUpdateInterval.Shake(6, 260);
    Result := False;
  end
  else if (FFrame.edtIndent.Value < 0) or (FFrame.edtIndent.Value > 500) then
  begin
    FFrame.edtIndent.Shake(6, 260);
    Result := False;
  end;
end;

procedure Register;
var
  EnvironmentOptions: INTAEnvironmentOptionsServices;
begin
  try
    if Supports(BorlandIDEServices, INTAEnvironmentOptionsServices, EnvironmentOptions) then
    begin
      if ErrorInlineOptionsIndex = nil then
      begin
        ErrorInlineOptionsIndex := TTulipErrorInlineAddInOptions.Create;
        EnvironmentOptions.RegisterAddInOptions(ErrorInlineOptionsIndex);
      end;
    end;
  except
    ErrorInlineOptionsIndex := nil;
  end;
end;

procedure UnRegister;
var
  EnvironmentOptions: INTAEnvironmentOptionsServices;
begin
  try
    if (ErrorInlineOptionsIndex <> nil) and
       Supports(BorlandIDEServices, INTAEnvironmentOptionsServices, EnvironmentOptions) then
    begin
      EnvironmentOptions.UnregisterAddInOptions(ErrorInlineOptionsIndex);
      ErrorInlineOptionsIndex := nil;
    end;
  except
    ErrorInlineOptionsIndex := nil;
  end;

  // Ensure TulipFluentMotion VCL VSync thread shuts down cleanly on IDE exit / BPL unload
  try
    TFluentMotionEngine.Shutdown;
  except
  end;
end;

initialization

finalization
  UnRegister;

end.
