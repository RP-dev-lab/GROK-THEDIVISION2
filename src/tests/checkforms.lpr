program checkforms;

{ Creates every project form so the LCL streams its .lfm. A bad property
  raises here, before the form is shown. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  SysUtils, Interfaces, Forms, uMain, uWizard, uItemEdit, uTextDlg;

procedure Check(const Name: string; Cls: TFormClass; var Ref);
var
  F: TForm;
begin
  WriteLn('streaming ', Name);
  try
    F := Cls.Create(nil);
  except
    on E: Exception do
    begin
      WriteLn('FAIL ', Name, ': ', E.Message);
      Halt(1);
    end;
  end;
  TForm(Ref) := F;
  WriteLn('ok ', Name);
end;

var
  W: TfrmWizard;
  E: TfrmItemEdit;
  T: TfrmText;
begin
  RequireDerivedFormResource := True;
  Application.Initialize;
  Check('TfrmWizard', TfrmWizard, W);
  Check('TfrmItemEdit', TfrmItemEdit, E);
  Check('TfrmText', TfrmText, T);
  Check('TfrmMain', TfrmMain, frmMain);
  W.Free;
  E.Free;
  T.Free;
  WriteLn('ALL FORMS STREAMED');
end.
