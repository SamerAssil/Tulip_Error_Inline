object TulipErrorInlineFrame: TTulipErrorInlineFrame
  Left = 0
  Top = 0
  Width = 424
  Height = 784
  TabOrder = 0
  object GroupBox1: TGroupBox
    Left = 16
    Top = 16
    Width = 376
    Height = 121
    Caption = 'Error'
    TabOrder = 0
    object cbxErrorFontColor: TColorBox
      Left = 159
      Top = 26
      Width = 145
      Height = 22
      Style = [cbStandardColors, cbExtendedColors, cbSystemColors, cbCustomColor]
      TabOrder = 0
      OnChange = OnColorOrStateChanged
    end
    object cbErrorEnabled: TCheckBox
      Left = 48
      Top = 29
      Width = 73
      Height = 17
      Caption = 'Error'
      TabOrder = 1
      OnClick = OnColorOrStateChanged
    end
    object cbWarningEnabled: TCheckBox
      Left = 48
      Top = 57
      Width = 73
      Height = 17
      Caption = 'Warning'
      TabOrder = 2
      OnClick = OnColorOrStateChanged
    end
    object cbxWarningFontColor: TColorBox
      Left = 159
      Top = 54
      Width = 145
      Height = 22
      Style = [cbStandardColors, cbExtendedColors, cbSystemColors, cbCustomColor]
      TabOrder = 3
      OnChange = OnColorOrStateChanged
    end
    object cbHintEnabled: TCheckBox
      Left = 48
      Top = 85
      Width = 73
      Height = 17
      Caption = 'Hint'
      TabOrder = 4
      OnClick = OnColorOrStateChanged
    end
    object cbxHintFontColor: TColorBox
      Left = 159
      Top = 82
      Width = 145
      Height = 22
      Style = [cbStandardColors, cbExtendedColors, cbSystemColors, cbCustomColor]
      TabOrder = 5
      OnChange = OnColorOrStateChanged
    end
  end
  object GroupBox4: TGroupBox
    Left = 207
    Top = 143
    Width = 185
    Height = 106
    Caption = 'Alignment'
    TabOrder = 1
    object Label5: TLabel
      Left = 19
      Top = 43
      Width = 28
      Height = 15
      Caption = 'Align'
    end
    object Label6: TLabel
      Left = 19
      Top = 72
      Width = 34
      Height = 15
      Caption = 'Indent'
    end
    object cbErrorAlign: TComboBox
      Left = 72
      Top = 40
      Width = 97
      Height = 23
      ItemIndex = 0
      TabOrder = 0
      Text = 'Left'
      OnChange = OnLayoutChanged
      Items.Strings = (
        'Left'
        'Right')
    end
    object edtIndent: TNumberBox
      Left = 72
      Top = 69
      Width = 97
      Height = 23
      MaxValue = 500.000000000000000000
      TabOrder = 1
      Value = 40.000000000000000000
      OnChangeValue = OnLayoutChanged
    end
  end
  object GroupBox5: TGroupBox
    Left = 16
    Top = 143
    Width = 185
    Height = 106
    Caption = 'Update Interval (ms)'
    TabOrder = 2
    object edtUpdateInterval: TNumberBox
      Left = 23
      Top = 40
      Width = 146
      Height = 23
      MinValue = 100.000000000000000000
      MaxValue = 60000.000000000000000000
      TabOrder = 0
      Value = 1000.000000000000000000
    end
  end
  object grpInteraction: TGroupBox
    Left = 16
    Top = 256
    Width = 376
    Height = 238
    Caption = 'Interaction && Display (Shift+Click: AI, Ctrl+Click: Web)'
    TabOrder = 3
    object lblClickAction: TLabel
      Left = 19
      Top = 26
      Width = 75
      Height = 15
      Caption = 'On Error Click'
    end
    object lblAIOutput: TLabel
      Left = 19
      Top = 54
      Width = 81
      Height = 15
      Caption = 'AI Reply Output'
    end
    object cbxClickAction: TComboBox
      Left = 112
      Top = 22
      Width = 244
      Height = 23
      Style = csDropDownList
      TabOrder = 0
      Items.Strings = (
        'Copy Error Message (Default)'
        'Ask IDE AI (Smart CodeInsight)'
        'Jump to Error Column'
        'Search Error Online'
        'Disabled')
    end
    object cbxAIOutput: TComboBox
      Left = 112
      Top = 50
      Width = 244
      Height = 23
      Style = csDropDownList
      TabOrder = 1
      Items.Strings = (
        'Popover + Messages (Default)'
        'Floating Popover Only'
        'IDE Messages Window Only')
    end
    object cbShowHoverButtons: TCheckBox
      Left = 19
      Top = 82
      Width = 340
      Height = 17
      Caption = 'Show quick action buttons (Copy / AI / Web) on hover'
      TabOrder = 2
    end
    object cbCompactMultiErrors: TCheckBox
      Left = 19
      Top = 106
      Width = 340
      Height = 17
      Caption = 'Compact multiple errors per line with count badge'
      TabOrder = 3
    end
    object cbShowErrorPopover: TCheckBox
      Left = 19
      Top = 130
      Width = 340
      Height = 17
      Caption = 'Show full-message popover on hover (long / multi errors)'
      TabOrder = 4
    end
    object cbShowBorder: TCheckBox
      Left = 19
      Top = 154
      Width = 340
      Height = 17
      Caption = 'Show border around inline message'
      TabOrder = 5
      OnClick = OnLayoutChanged
    end
    object cbEnableAnimations: TCheckBox
      Left = 19
      Top = 178
      Width = 340
      Height = 17
      Caption = 'Enable smooth animations (Fade + Slide)'
      TabOrder = 6
    end
    object cbEnableTokenEffect: TCheckBox
      Left = 19
      Top = 206
      Width = 340
      Height = 17
      Caption = 'Pulse error token when hovering over message'
      TabOrder = 7
    end
  end
  object grpPreview: TGroupBox
    Left = 16
    Top = 502
    Width = 376
    Height = 64
    Caption = 'Live Preview (Click badge to test)'
    TabOrder = 4
    object pnlPreviewBadge: TPanel
      Left = 14
      Top = 24
      Width = 340
      Height = 26
      Cursor = crHandPoint
      BevelOuter = bvNone
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Consolas'
      Font.Style = [fsBold]
      ParentBackground = False
      ParentFont = False
      StyleElements = []
      TabOrder = 0
      OnClick = OnPreviewBadgeClick
    end
  end
  object grpQuickFix: TGroupBox
    Left = 16
    Top = 574
    Width = 376
    Height = 196
    Caption = 'Quick Fix (Experimental '#8212' don''t expect miracles!)'
    TabOrder = 5
    object cbEnableQuickFix: TCheckBox
      Left = 19
      Top = 22
      Width = 340
      Height = 17
      Caption = 'Enable Quick Fix (Master Switch)'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 0
      OnClick = OnQuickFixMasterToggle
    end
    object cbQuickFixConfirm: TCheckBox
      Left = 32
      Top = 46
      Width = 326
      Height = 17
      Caption = 'Confirm with Diff preview before applying fix'
      TabOrder = 1
    end
    object cbRuleAddUnit: TCheckBox
      Left = 32
      Top = 72
      Width = 326
      Height = 17
      Caption = 'E2003 '#8212' Add missing unit to uses'
      TabOrder = 2
    end
    object cbRuleInitVar: TCheckBox
      Left = 32
      Top = 96
      Width = 326
      Height = 17
      Caption = 'W1036 '#8212' Initialize uninitialized variable'
      TabOrder = 3
    end
    object cbRuleRemoveUnused: TCheckBox
      Left = 32
      Top = 120
      Width = 326
      Height = 17
      Caption = 'H2164 '#8212' Remove unused variable'
      TabOrder = 4
    end
    object cbRuleInsertSemi: TCheckBox
      Left = 32
      Top = 144
      Width = 326
      Height = 17
      Caption = 'E2029 '#8212' Insert missing semicolon '';'''
      TabOrder = 5
    end
    object cbRuleSuppressWarn: TCheckBox
      Left = 32
      Top = 168
      Width = 326
      Height = 17
      Caption = 'Wxxxx/Hxxxx '#8212' Suppress warning on line ({$WARN})'
      TabOrder = 6
    end
  end
end
