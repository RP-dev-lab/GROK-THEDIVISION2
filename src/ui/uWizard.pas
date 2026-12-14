unit uWizard;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls,
  uConfig;

type
  TfrmWizard = class(TForm)
    lblInfo: TLabel;
    lblHost: TLabel;
    lblPort: TLabel;
    lblDatabase: TLabel;
    lblUser: TLabel;
    lblPassword: TLabel;
    edHost: TEdit;
    edPort: TEdit;
    edDatabase: TEdit;
    edUser: TEdit;
    edPassword: TEdit;
    btnCreate: TButton;
    btnExisting: TButton;
    btnCancel: TButton;
  end;

function RunSetupWizard(Cfg: TAppConfig): Boolean;

var
  frmWizard: TfrmWizard;

implementation

uses
  uDatabase, uMigrate, uTheme;

{$R *.lfm}

function RunSetupWizard(Cfg: TAppConfig): Boolean;
var
  Dlg: TfrmWizard;
  Choice: Integer;
  Session: TDbSession;
begin
  Result := False;
  Dlg := TfrmWizard.Create(nil);
  try
    Dlg.edHost.Text := Cfg.Host;
    Dlg.edPort.Text := IntToStr(Cfg.Port);
    Dlg.edDatabase.Text := Cfg.DatabasePath;
    Dlg.edUser.Text := Cfg.UserName;
    Dlg.edPassword.Text := Cfg.Password;
    Choice := Dlg.ShowModal;
    if Choice = mrCancel then
      Exit;
    Cfg.Host := Trim(Dlg.edHost.Text);
    Cfg.Port := StrToIntDef(Trim(Dlg.edPort.Text), 3050);
    Cfg.DatabasePath := Trim(Dlg.edDatabase.Text);
    Cfg.UserName := Trim(Dlg.edUser.Text);
    Cfg.Password := Dlg.edPassword.Text;
    Cfg.Charset := 'UTF8';
    if Cfg.FileName = '' then
      Cfg.FileName := DefaultConfigPath;
    if Cfg.DataRoot = '' then
      Cfg.DataRoot := DetectDataRoot(ExtractFilePath(Cfg.FileName));
    Cfg.SaveToFile;
    Session := TDbSession.Create(Cfg);
    try
      try
        if Choice = mrYes then
          Session.CreateDatabase;
        Session.Connect;
        ApplyMigrations(Session);
        Session.Disconnect;
        Result := True;
      except
        on E: Exception do
        begin
          ShowMessage(DbErrorText(E));
          Result := False;
        end;
      end;
    finally
      Session.Free;
    end;
  finally
    Dlg.Free;
  end;
end;

end.
