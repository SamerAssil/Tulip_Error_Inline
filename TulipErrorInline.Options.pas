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
  private
    FClickGroup: TGroupBox;
    FLblClickAction: TLabel;
    FCbxClickAction: TComboBox;
    FLblAIOutput: TLabel;
    FCbxAIOutput: TComboBox;
    FCbShowHoverButtons: TCheckBox;
    FCbCompactMultiErrors: TCheckBox;
    FCbShowErrorPopover: TCheckBox;
    FCbShowBorder: TCheckBox;
    FCbEnableAnimations: TCheckBox;
    FPreviewGroup: TGroupBox;
    FPreviewBadge: TPanel;
    FPreviewSeverity: Integer;
    FQuickFixGroup: TGroupBox;
    FCbEnableQuickFix: TCheckBox;
    FCbQuickFixConfirm: TCheckBox;
    FCbRuleAddUnit: TCheckBox;
    FCbRuleInitVar: TCheckBox;
    FCbRuleRemoveUnused: TCheckBox;
    FCbRuleInsertSemi: TCheckBox;
    FCbRuleSuppressWarn: TCheckBox;
    FIsInitializing: Boolean;
    FIsDestroying: Boolean;
    FPreviewToken: Integer;
    FLifeToken: IFrameLifeToken;
    procedure OnColorOrStateChanged(Sender: TObject);
    procedure OnLayoutChanged(Sender: TObject);
    procedure OnQuickFixMasterToggle(Sender: TObject);
    procedure OnPreviewBadgeClick(Sender: TObject);
    procedure UpdatePreview(const AAnimate: Boolean);
  public
    destructor Destroy; override;
    procedure SetupMotionUI;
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

procedure TTulipErrorInlineFrame.SetupMotionUI;
begin
  if Assigned(FPreviewGroup) then
    Exit;

  FPreviewSeverity := 1;

  // Expand frame to host Interaction, Live Preview & Quick Fix groups without modifying the DFM
  if Height < 752 then
    Height := 752;

  // Click Action & Quick Buttons GroupBox
  FClickGroup := TGroupBox.Create(Self);
  FClickGroup.Parent := Self;
  FClickGroup.Left := 16;
  FClickGroup.Top := 256;
  FClickGroup.Width := 376;
  FClickGroup.Height := 210;
  FClickGroup.Caption := 'Interaction && Display (Shift+Click: AI, Ctrl+Click: Web)';

  FLblClickAction := TLabel.Create(Self);
  FLblClickAction.Parent := FClickGroup;
  FLblClickAction.Left := 19;
  FLblClickAction.Top := 26;
  FLblClickAction.Caption := 'On Error Click';

  FCbxClickAction := TComboBox.Create(Self);
  FCbxClickAction.Parent := FClickGroup;
  FCbxClickAction.Style := csDropDownList;
  FCbxClickAction.Left := 112;
  FCbxClickAction.Top := 22;
  FCbxClickAction.Width := 244;
  FCbxClickAction.Items.Add('Copy Error Message (Default)');
  FCbxClickAction.Items.Add('Ask IDE AI (Smart CodeInsight)');
  FCbxClickAction.Items.Add('Jump to Error Column');
  FCbxClickAction.Items.Add('Search Error Online');
  FCbxClickAction.Items.Add('Disabled');
  FCbxClickAction.ItemIndex := Ord(ErrorClickAction);

  FLblAIOutput := TLabel.Create(Self);
  FLblAIOutput.Parent := FClickGroup;
  FLblAIOutput.Left := 19;
  FLblAIOutput.Top := 54;
  FLblAIOutput.Caption := 'AI Reply Output';

  FCbxAIOutput := TComboBox.Create(Self);
  FCbxAIOutput.Parent := FClickGroup;
  FCbxAIOutput.Style := csDropDownList;
  FCbxAIOutput.Left := 112;
  FCbxAIOutput.Top := 50;
  FCbxAIOutput.Width := 244;
  FCbxAIOutput.Items.Add('Popover + Messages (Default)');
  FCbxAIOutput.Items.Add('Floating Popover Only');
  FCbxAIOutput.Items.Add('IDE Messages Window Only');
  FCbxAIOutput.ItemIndex := Ord(AIOutputTarget);

  FCbShowHoverButtons := TCheckBox.Create(Self);
  FCbShowHoverButtons.Parent := FClickGroup;
  FCbShowHoverButtons.Left := 19;
  FCbShowHoverButtons.Top := 82;
  FCbShowHoverButtons.Width := 340;
  FCbShowHoverButtons.Caption := 'Show quick action buttons (Copy / AI / Web) on hover';
  FCbShowHoverButtons.Checked := ShowHoverButtons;

  FCbCompactMultiErrors := TCheckBox.Create(Self);
  FCbCompactMultiErrors.Parent := FClickGroup;
  FCbCompactMultiErrors.Left := 19;
  FCbCompactMultiErrors.Top := 106;
  FCbCompactMultiErrors.Width := 340;
  FCbCompactMultiErrors.Caption := 'Compact multiple errors per line with count badge';
  FCbCompactMultiErrors.Checked := CompactMultiErrors;

  FCbShowErrorPopover := TCheckBox.Create(Self);
  FCbShowErrorPopover.Parent := FClickGroup;
  FCbShowErrorPopover.Left := 19;
  FCbShowErrorPopover.Top := 130;
  FCbShowErrorPopover.Width := 340;
  FCbShowErrorPopover.Caption := 'Show full-message popover on hover (long / multi errors)';
  FCbShowErrorPopover.Checked := ShowErrorPopover;

  FCbShowBorder := TCheckBox.Create(Self);
  FCbShowBorder.Parent := FClickGroup;
  FCbShowBorder.Left := 19;
  FCbShowBorder.Top := 154;
  FCbShowBorder.Width := 340;
  FCbShowBorder.Caption := 'Show border around inline message';
  FCbShowBorder.Checked := ShowBorder;
  FCbShowBorder.OnClick := OnLayoutChanged;

  FCbEnableAnimations := TCheckBox.Create(Self);
  FCbEnableAnimations.Parent := FClickGroup;
  FCbEnableAnimations.Left := 19;
  FCbEnableAnimations.Top := 178;
  FCbEnableAnimations.Width := 340;
  FCbEnableAnimations.Caption := 'Enable smooth animations (Fade + Slide)';
  FCbEnableAnimations.Checked := EnableAnimations;

  // Live Preview GroupBox
  FPreviewGroup := TGroupBox.Create(Self);
  FPreviewGroup.Parent := Self;
  FPreviewGroup.Left := 16;
  FPreviewGroup.Top := 474;
  FPreviewGroup.Width := 376;
  FPreviewGroup.Height := 64;
  FPreviewGroup.Caption := 'Live Preview (Click badge to test)';

  FPreviewBadge := TPanel.Create(Self);
  FPreviewBadge.Parent := FPreviewGroup;
  FPreviewBadge.ParentBackground := False;
  FPreviewBadge.StyleElements := [];
  FPreviewBadge.BevelOuter := bvNone;
  FPreviewBadge.BorderStyle := bsNone;
  FPreviewBadge.Cursor := crHandPoint;
  FPreviewBadge.Height := 26;
  FPreviewBadge.Width := 340;
  FPreviewBadge.Top := 24;
  FPreviewBadge.Left := 14;
  FPreviewBadge.Font.Name := 'Consolas';
  FPreviewBadge.Font.Size := 9;
  FPreviewBadge.Font.Style := [fsBold];
  FPreviewBadge.OnClick := OnPreviewBadgeClick;

  // Quick Fix GroupBox
  FQuickFixGroup := TGroupBox.Create(Self);
  FQuickFixGroup.Parent := Self;
  FQuickFixGroup.Left := 16;
  FQuickFixGroup.Top := 546;
  FQuickFixGroup.Width := 376;
  FQuickFixGroup.Height := 196;
  FQuickFixGroup.Caption := 'Quick Fix (Experimental '#$2014' don''t expect miracles!)';

  FCbEnableQuickFix := TCheckBox.Create(Self);
  FCbEnableQuickFix.Parent := FQuickFixGroup;
  FCbEnableQuickFix.Left := 19;
  FCbEnableQuickFix.Top := 22;
  FCbEnableQuickFix.Width := 340;
  FCbEnableQuickFix.Caption := 'Enable Quick Fix (Master Switch)';
  FCbEnableQuickFix.Font.Style := [fsBold];
  FCbEnableQuickFix.Checked := EnableQuickFix;
  FCbEnableQuickFix.OnClick := OnQuickFixMasterToggle;

  FCbQuickFixConfirm := TCheckBox.Create(Self);
  FCbQuickFixConfirm.Parent := FQuickFixGroup;
  FCbQuickFixConfirm.Left := 32;
  FCbQuickFixConfirm.Top := 46;
  FCbQuickFixConfirm.Width := 326;
  FCbQuickFixConfirm.Caption := 'Confirm with Diff preview before applying fix';
  FCbQuickFixConfirm.Checked := QuickFixConfirmBeforeApply;

  FCbRuleAddUnit := TCheckBox.Create(Self);
  FCbRuleAddUnit.Parent := FQuickFixGroup;
  FCbRuleAddUnit.Left := 32;
  FCbRuleAddUnit.Top := 72;
  FCbRuleAddUnit.Width := 326;
  FCbRuleAddUnit.Caption := 'E2003 '#$2014' Add missing unit to uses';
  FCbRuleAddUnit.Checked := qfrAddMissingUnit in QuickFixRules;

  FCbRuleInitVar := TCheckBox.Create(Self);
  FCbRuleInitVar.Parent := FQuickFixGroup;
  FCbRuleInitVar.Left := 32;
  FCbRuleInitVar.Top := 96;
  FCbRuleInitVar.Width := 326;
  FCbRuleInitVar.Caption := 'W1036 '#$2014' Initialize uninitialized variable';
  FCbRuleInitVar.Checked := qfrInitVariable in QuickFixRules;

  FCbRuleRemoveUnused := TCheckBox.Create(Self);
  FCbRuleRemoveUnused.Parent := FQuickFixGroup;
  FCbRuleRemoveUnused.Left := 32;
  FCbRuleRemoveUnused.Top := 120;
  FCbRuleRemoveUnused.Width := 326;
  FCbRuleRemoveUnused.Caption := 'H2164 '#$2014' Remove unused variable';
  FCbRuleRemoveUnused.Checked := qfrRemoveUnusedVar in QuickFixRules;

  FCbRuleInsertSemi := TCheckBox.Create(Self);
  FCbRuleInsertSemi.Parent := FQuickFixGroup;
  FCbRuleInsertSemi.Left := 32;
  FCbRuleInsertSemi.Top := 144;
  FCbRuleInsertSemi.Width := 326;
  FCbRuleInsertSemi.Caption := 'E2029 '#$2014' Insert missing semicolon '';''';
  FCbRuleInsertSemi.Checked := qfrInsertSemicolon in QuickFixRules;

  FCbRuleSuppressWarn := TCheckBox.Create(Self);
  FCbRuleSuppressWarn.Parent := FQuickFixGroup;
  FCbRuleSuppressWarn.Left := 32;
  FCbRuleSuppressWarn.Top := 168;
  FCbRuleSuppressWarn.Width := 326;
  FCbRuleSuppressWarn.Caption := 'Wxxxx/Hxxxx '#$2014' Suppress warning on line ({$WARN})';
  FCbRuleSuppressWarn.Checked := qfrSuppressWarning in QuickFixRules;

  OnQuickFixMasterToggle(nil);

  // Bind live UI events
  cbxErrorFontColor.OnChange := OnColorOrStateChanged;
  cbxWarningFontColor.OnChange := OnColorOrStateChanged;
  cbxHintFontColor.OnChange := OnColorOrStateChanged;
  cbErrorEnabled.OnClick := OnColorOrStateChanged;
  cbWarningEnabled.OnClick := OnColorOrStateChanged;
  cbHintEnabled.OnClick := OnColorOrStateChanged;
  cbErrorAlign.OnChange := OnLayoutChanged;
  edtIndent.OnChangeValue := OnLayoutChanged;

  UpdatePreview(False);
end;

procedure TTulipErrorInlineFrame.StopAllAnimations;
begin
  Inc(FPreviewToken);
  try
    if Assigned(FPreviewBadge) then FPreviewBadge.StopMotion;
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
  if not Assigned(FCbEnableQuickFix) then
    Exit;
  MasterOn := FCbEnableQuickFix.Checked;
  if Assigned(FCbQuickFixConfirm) then FCbQuickFixConfirm.Enabled := MasterOn;
  if Assigned(FCbRuleAddUnit) then FCbRuleAddUnit.Enabled := MasterOn;
  if Assigned(FCbRuleInitVar) then FCbRuleInitVar.Enabled := MasterOn;
  if Assigned(FCbRuleRemoveUnused) then FCbRuleRemoveUnused.Enabled := MasterOn;
  if Assigned(FCbRuleInsertSemi) then FCbRuleInsertSemi.Enabled := MasterOn;
  if Assigned(FCbRuleSuppressWarn) then FCbRuleSuppressWarn.Enabled := MasterOn;
end;

procedure TTulipErrorInlineFrame.OnPreviewBadgeClick(Sender: TObject);
var
  PrevCaption: string;
  PrevFontColor, PrevBgColor, GreenBg: TColor;
  Token: Integer;
  LifeToken: IFrameLifeToken;
begin
  if FIsDestroying or (not Assigned(FPreviewBadge)) or (not Assigned(FCbxClickAction)) then
    Exit;

  if FCbxClickAction.ItemIndex = Ord(caNone) then
    Exit;

  // Guard against rapid double/triple clicks capturing mid-animation state
  FPreviewBadge.StopMotion;
  UpdatePreview(False);
  Inc(FPreviewToken);
  Token := FPreviewToken;
  if not Assigned(FLifeToken) then
    FLifeToken := TFrameLifeToken.Create;
  LifeToken := FLifeToken;

  PrevCaption := FPreviewBadge.Caption;
  PrevFontColor := FPreviewBadge.Font.Color;
  PrevBgColor := FPreviewBadge.Color;
  GreenBg := TFluentColorHelper.Lerp(Color, $005B9E2E, 0.18);

  case TErrorClickAction(FCbxClickAction.ItemIndex) of
    caCopy:         FPreviewBadge.Caption := '  '#$2713' Copied  ';
    caAskIDEAI:     FPreviewBadge.Caption := '  Asking AI...  ';
    caJumpToColumn: FPreviewBadge.Caption := '  '#$2192' Jumped to Col 12  ';
    caSearchOnline: FPreviewBadge.Caption := '  '#$2197' Searching Online...  ';
  end;
  FPreviewBadge.Font.Color := EnsureReadableContrast($005B9E2E, GreenBg, 4.5);

  try
    FPreviewBadge.Motion
      .ColorTo(GreenBg, 140)
      .WithEase(TFluentEase.OutCubic)
      .&Then
      .Wait(550)
      .&Then
      .ColorTo(PrevBgColor, 200)
      .WithEase(TFluentEase.OutCubic)
      .OnComplete(procedure
        begin
          if LifeToken.IsAlive and (not FIsDestroying) and (Token = FPreviewToken) and Assigned(FPreviewBadge) then
          begin
            FPreviewBadge.Caption := PrevCaption;
            FPreviewBadge.Font.Color := PrevFontColor;
          end;
        end)
      .Start;
  except
    FPreviewBadge.Caption := PrevCaption;
    FPreviewBadge.Font.Color := PrevFontColor;
    FPreviewBadge.Color := PrevBgColor;
  end;
end;

procedure TTulipErrorInlineFrame.UpdatePreview(const AAnimate: Boolean);
var
  TextColor, BgColor, BaseBg: TColor;
  SampleText: string;
  IsEnabled: Boolean;
  TargetX, IndentPreview, MaxX: Integer;
begin
  if not Assigned(FPreviewBadge) or not Assigned(FPreviewGroup) then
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
    FPreviewBadge.Font.Color := EnsureReadableContrast(TextColor, BgColor, 4.5);
    FPreviewBadge.Caption := '  ' + SampleText + '  ';
  end
  else
  begin
    BgColor := clBtnFace;
    FPreviewBadge.Font.Color := clGrayText;
    FPreviewBadge.Caption := '  (Disabled)  ';
  end;

  if Assigned(FCbShowBorder) and FCbShowBorder.Checked then
    FPreviewBadge.BorderStyle := bsSingle
  else
    FPreviewBadge.BorderStyle := bsNone;

  // Map indent (0..500) proportionally inside preview group width
  IndentPreview := EnsureRange(Round(edtIndent.Value * 0.25), 8, 110);
  MaxX := Max(12, FPreviewGroup.ClientWidth - FPreviewBadge.Width - 12);

  if cbErrorAlign.ItemIndex = Ord(eaRight) then
    TargetX := EnsureRange(FPreviewGroup.ClientWidth - FPreviewBadge.Width - IndentPreview, 12, MaxX)
  else
    TargetX := EnsureRange(IndentPreview, 12, MaxX);

  if not AAnimate then
  begin
    FPreviewBadge.Color := BgColor;
    FPreviewBadge.Left := TargetX;
    Exit;
  end;

  try
    FPreviewBadge.Motion
      .ColorTo(BgColor, 180)
      .MoveTo(TargetX, FPreviewBadge.Top, 180)
      .WithEase(TFluentEase.OutCubic)
      .Start;
  except
    FPreviewBadge.Color := BgColor;
    FPreviewBadge.Left := TargetX;
  end;
end;

procedure TTulipErrorInlineFrame.SaveSettings;
var
  Reg: TRegistry;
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

          if Assigned(FCbxClickAction) and
             (FCbxClickAction.ItemIndex >= Ord(Low(TErrorClickAction))) and
             (FCbxClickAction.ItemIndex <= Ord(High(TErrorClickAction))) then
            ErrorClickAction := TErrorClickAction(FCbxClickAction.ItemIndex)
          else
            ErrorClickAction := caCopy;

          Reg.WriteInteger(CLICK_ACTION, Ord(ErrorClickAction));

          if Assigned(FCbShowHoverButtons) then
            ShowHoverButtons := FCbShowHoverButtons.Checked;
          Reg.WriteBool(SHOW_HOVER_BUTTONS, ShowHoverButtons);

          if Assigned(FCbCompactMultiErrors) then
            CompactMultiErrors := FCbCompactMultiErrors.Checked;
          Reg.WriteBool(COMPACT_MULTI_ERRORS, CompactMultiErrors);

          if Assigned(FCbShowErrorPopover) then
            ShowErrorPopover := FCbShowErrorPopover.Checked;
          Reg.WriteBool(SHOW_ERROR_POPOVER, ShowErrorPopover);

          if Assigned(FCbShowBorder) then
            ShowBorder := FCbShowBorder.Checked;
          Reg.WriteBool(SHOW_BORDER, ShowBorder);

          if Assigned(FCbEnableAnimations) then
            EnableAnimations := FCbEnableAnimations.Checked;
          Reg.WriteBool(ENABLE_ANIMATIONS, EnableAnimations);

          if Assigned(FCbEnableQuickFix) then
            EnableQuickFix := FCbEnableQuickFix.Checked;
          Reg.WriteBool(ENABLE_QUICK_FIX, EnableQuickFix);

          if Assigned(FCbQuickFixConfirm) then
            QuickFixConfirmBeforeApply := FCbQuickFixConfirm.Checked;
          Reg.WriteBool(QUICK_FIX_CONFIRM, QuickFixConfirmBeforeApply);

          QuickFixRules := [];
          if Assigned(FCbRuleAddUnit) and FCbRuleAddUnit.Checked then Include(QuickFixRules, qfrAddMissingUnit);
          if Assigned(FCbRuleInitVar) and FCbRuleInitVar.Checked then Include(QuickFixRules, qfrInitVariable);
          if Assigned(FCbRuleRemoveUnused) and FCbRuleRemoveUnused.Checked then Include(QuickFixRules, qfrRemoveUnusedVar);
          if Assigned(FCbRuleInsertSemi) and FCbRuleInsertSemi.Checked then Include(QuickFixRules, qfrInsertSemicolon);
          if Assigned(FCbRuleSuppressWarn) and FCbRuleSuppressWarn.Checked then Include(QuickFixRules, qfrSuppressWarning);

          var RulesMask: Integer := 0;
          for var R := Low(TQuickFixRule) to High(TQuickFixRule) do
            if R in QuickFixRules then
              RulesMask := RulesMask or (1 shl Ord(R));
          Reg.WriteInteger(QUICK_FIX_RULES, RulesMask);

          if Assigned(FCbxAIOutput) and
             (FCbxAIOutput.ItemIndex >= Ord(Low(TAIOutputTarget))) and
             (FCbxAIOutput.ItemIndex <= Ord(High(TAIOutputTarget))) then
            AIOutputTarget := TAIOutputTarget(FCbxAIOutput.ItemIndex)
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
    except
      // Keep UI responsive even if loading properties fails
    end;
    FFrame.FIsInitializing := False;

    FFrame.SetupMotionUI;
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
