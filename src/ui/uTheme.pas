unit uTheme;

{$mode objfpc}{$H+}

interface

uses
  Graphics, Controls, Forms, StdCtrls, ExtCtrls, ComCtrls, Grids;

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

implementation

procedure PaintControl(C: TControl; Dark: Boolean);
var
  I: Integer;
begin
  if not Dark then
    Exit;
  if C is TForm then
  begin
    TForm(C).Color := ColBg;
    TForm(C).Font.Color := ColText;
  end
  else if C is TPanel then
  begin
    TPanel(C).Color := ColPanel;
    TPanel(C).Font.Color := ColText;
    TPanel(C).ParentBackground := False;
  end
  else if C is TLabel then
    TLabel(C).Font.Color := ColText
  else if C is TEdit then
  begin
    TEdit(C).Color := ColEdit;
    TEdit(C).Font.Color := ColText;
  end
  else if C is TMemo then
  begin
    TMemo(C).Color := ColEdit;
    TMemo(C).Font.Color := ColText;
  end
  else if C is TComboBox then
  begin
    TComboBox(C).Color := ColEdit;
    TComboBox(C).Font.Color := ColText;
  end
  else if C is TListBox then
  begin
    TListBox(C).Color := ColEdit;
    TListBox(C).Font.Color := ColText;
  end
  else if C is TCheckBox then
    TCheckBox(C).Font.Color := ColText
  else if C is TRadioButton then
    TRadioButton(C).Font.Color := ColText
  else if C is TGroupBox then
  begin
    TGroupBox(C).Color := ColPanel;
    TGroupBox(C).Font.Color := ColText;
    TGroupBox(C).ParentBackground := False;
  end
  else if C is TStringGrid then
  begin
    TStringGrid(C).Color := ColGrid;
    TStringGrid(C).Font.Color := ColText;
    TStringGrid(C).FixedColor := ColHeader;
    TStringGrid(C).AlternateColor := ColPanel;
  end
  else if C is TPageControl then
    TPageControl(C).Font.Color := ColText
  else if C is TTabSheet then
  begin
    TTabSheet(C).Color := ColBg;
    TTabSheet(C).Font.Color := ColText;
  end
  else if C is TStatusBar then
    TStatusBar(C).Font.Color := ColText;
  if C is TWinControl then
    for I := 0 to TWinControl(C).ControlCount - 1 do
      PaintControl(TWinControl(C).Controls[I], Dark);
end;

procedure ApplyTheme(AControl: TControl; Dark: Boolean);
begin
  PaintControl(AControl, Dark);
end;

end.
