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
  System.win.Registry, System.Math, ToolsAPI,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.NumberBox, TulipErrorInline.common;

type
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
  public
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

{ TTulipErrorInlineFrame }

procedure TTulipErrorInlineFrame.LoadSettings;
begin
  TulipErrorInline.common.LoadSettings;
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

        Reg.CloseKey;
      end;
    finally
      Reg.Free;
    end;
  except
    // Safeguard to prevent IDE Options dialog crashes
  end;
end;

{ TTulipErrorInlineAddInOptions }

procedure TTulipErrorInlineAddInOptions.DialogClosed(Accepted: Boolean);
begin
  // Critical fix: prevent Access Violation if user clicked OK without viewing the frame
  if Accepted and Assigned(FFrame) then
  begin
    try
      FFrame.SaveSettings;
      RepaintAllEditors;
    except
      // Guard against any unexpected failure during settings persistence
    end;
  end;
  FFrame := nil;
end;

procedure TTulipErrorInlineAddInOptions.FrameCreated(AFrame: TCustomFrame);
begin
  if AFrame is TTulipErrorInlineFrame then
  begin
    FFrame := TTulipErrorInlineFrame(AFrame);
    try
      FFrame.LoadSettings;
      FFrame.cbxErrorFontColor.Selected := ErrorInfo.Color;
      FFrame.cbErrorEnabled.Checked := ErrorInfo.Enabled;

      FFrame.cbxWarningFontColor.Selected := WarningInfo.Color;
      FFrame.cbWarningEnabled.Checked := WarningInfo.Enabled;

      FFrame.cbxHintFontColor.Selected := HintInfo.Color;
      FFrame.cbHintEnabled.Checked := HintInfo.Enabled;

      FFrame.edtUpdateInterval.Value := UpdateInterval;
      FFrame.edtIndent.Value := ErrorIndent;
      FFrame.cbErrorAlign.ItemIndex := Ord(ErrorAlign);
    except
      // Keep UI responsive even if loading properties fails
    end;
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
end;

initialization

finalization
  UnRegister;

end.
