unit uTheme;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Graphics, Controls, Forms, StdCtrls, ExtCtrls, ComCtrls, Grids;

const
  ColBg = TColor($001C1A18);
  ColPanel = TColor($00282420);
  ColText = TColor($00E8E2D8);
  ColMuted = TColor($00A89888);
  ColAccent = TColor($001A6AFF);
  ColEdit = TColor($00322C26);
  ColGrid = TColor($00221E1C);
  ColHeader = TColor($00383028);
  ColSelect = TColor($00403830);

procedure ApplyTheme(AControl: TControl; Dark: Boolean);
{ Database errors from a French Windows install arrive in CP_ACP. }
function DbErrorText(E: Exception): string;

implementation

uses
  LazUTF8
  {$IFDEF WINDOWS}
  , db
  {$ENDIF}
  ;

function DbErrorText(E: Exception): string;
begin
  Result := E.Message;
  {$IFDEF WINDOWS}
  if E is EDatabaseError then
    Result := WinCPToUTF8(E.Message);
  {$ENDIF}
end;

procedure PaintControl(C: TControl; Dark: Boolean);
var
  I: Integer;
  Bg, Edit, Text: TColor;
begin
  if Dark then
  begin
    Bg := ColBg;
    Edit := ColEdit;
    Text := ColText;
  end
  else
  begin
    Bg := clBtnFace;
    Edit := clWindow;
    Text := clWindowText;
  end;
  if C is TForm then
  begin
    TForm(C).Color := Bg;
    TForm(C).Font.Color := Text;
  end
  else if C is TPanel then
  begin
    if Dark then
      TPanel(C).Color := ColPanel
    else
      TPanel(C).Color := clBtnFace;
    TPanel(C).Font.Color := Text;
    TPanel(C).ParentBackground := not Dark;
  end
  else if C is TLabel then
    TLabel(C).Font.Color := Text
  else if C is TEdit then
  begin
    TEdit(C).Color := Edit;
    TEdit(C).Font.Color := Text;
  end
  else if C is TMemo then
  begin
    TMemo(C).Color := Edit;
    TMemo(C).Font.Color := Text;
  end
  else if C is TComboBox then
  begin
    TComboBox(C).Color := Edit;
    TComboBox(C).Font.Color := Text;
  end
  else if C is TListBox then
  begin
    TListBox(C).Color := Edit;
    TListBox(C).Font.Color := Text;
  end
  else if C is TCheckBox then
    TCheckBox(C).Font.Color := Text
  else if C is TRadioButton then
    TRadioButton(C).Font.Color := Text
  else if C is TGroupBox then
  begin
    if Dark then
      TGroupBox(C).Color := ColPanel
    else
      TGroupBox(C).Color := clBtnFace;
    TGroupBox(C).Font.Color := Text;
    TGroupBox(C).ParentBackground := not Dark;
  end
  else if C is TStringGrid then
  begin
    if Dark then
    begin
      TStringGrid(C).Color := ColGrid;
      TStringGrid(C).FixedColor := ColHeader;
      TStringGrid(C).AlternateColor := ColPanel;
    end
    else
    begin
      TStringGrid(C).Color := clWindow;
      TStringGrid(C).FixedColor := clBtnFace;
      TStringGrid(C).AlternateColor := clWindow;
    end;
    TStringGrid(C).Font.Color := Text;
  end
  else if C is TPageControl then
    TPageControl(C).Font.Color := Text
  else if C is TTabSheet then
  begin
    TTabSheet(C).Color := Bg;
    TTabSheet(C).Font.Color := Text;
  end
  else if C is TStatusBar then
    TStatusBar(C).Font.Color := Text;
  if C is TWinControl then
    for I := 0 to TWinControl(C).ControlCount - 1 do
      PaintControl(TWinControl(C).Controls[I], Dark);
end;

procedure ApplyTheme(AControl: TControl; Dark: Boolean);
begin
  PaintControl(AControl, Dark);
end;

end.
