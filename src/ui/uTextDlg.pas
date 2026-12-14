unit uTextDlg;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls;

type
  TfrmText = class(TForm)
    pnlBottom: TPanel;
    btnClose: TButton;
    memText: TMemo;
    procedure btnCloseClick(Sender: TObject);
  end;

procedure ShowText(const ACaption, ABody: string);

var
  frmText: TfrmText;

implementation

{$R *.lfm}

procedure ShowText(const ACaption, ABody: string);
var
  Dlg: TfrmText;
begin
  Dlg := TfrmText.Create(nil);
  try
    Dlg.Caption := ACaption;
    Dlg.memText.Text := ABody;
    Dlg.ShowModal;
  finally
    Dlg.Free;
  end;
end;

procedure TfrmText.btnCloseClick(Sender: TObject);
begin
  Close;
end;

end.
