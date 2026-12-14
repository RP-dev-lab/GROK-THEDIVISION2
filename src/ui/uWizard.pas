unit uWizard;

{$mode objfpc}{$H+}

interface

uses
  uConfig;

function RunSetupWizard(Cfg: TAppConfig): Boolean;

implementation

uses
  SysUtils, Forms, Controls, StdCtrls, ExtCtrls, Dialogs, uDatabase, uMigrate;

function RunSetupWizard(Cfg: TAppConfig): Boolean;
var
  F: TForm;
  Host, Database, User, Password: TEdit;
  Port: TEdit;
  Info: TLabel;
  OkCreate, OkExisting, Cancel: TButton;
  Choice: Integer;
  Session: TDbSession;
begin
  Result := False;
  F := TForm.Create(nil);
  try
    F.Caption := 'Premier démarrage — base Firebird';
    F.Position := poScreenCenter;
    F.BorderStyle := bsDialog;
    F.ClientWidth := 560;
    F.ClientHeight := 360;
    Info := TLabel.Create(F);
    Info.Parent := F;
    Info.Left := 16;
    Info.Top := 12;
    Info.Width := 528;
    Info.Height := 64;
    Info.WordWrap := True;
    Info.Caption :=
      'Indiquez le serveur Firebird local. Le fichier .fdb doit être accessible ' +
      'par le compte du service Firebird. Le mot de passe est enregistré dans division2.ini.';
    Host := TEdit.Create(F);
    Host.Parent := F;
    Host.Left := 160;
    Host.Top := 88;
    Host.Width := 360;
    Host.Text := Cfg.Host;
    with TLabel.Create(F) do
    begin
      Parent := F;
      Left := 16;
      Top := 92;
      Caption := 'Hôte';
    end;
    Port := TEdit.Create(F);
    Port.Parent := F;
    Port.Left := 160;
    Port.Top := 120;
    Port.Width := 80;
    Port.Text := IntToStr(Cfg.Port);
    with TLabel.Create(F) do
    begin
      Parent := F;
      Left := 16;
      Top := 124;
      Caption := 'Port';
    end;
    Database := TEdit.Create(F);
    Database.Parent := F;
    Database.Left := 160;
    Database.Top := 152;
    Database.Width := 360;
    Database.Text := Cfg.DatabasePath;
    with TLabel.Create(F) do
    begin
      Parent := F;
      Left := 16;
      Top := 156;
      Caption := 'Fichier .fdb';
    end;
    User := TEdit.Create(F);
    User.Parent := F;
    User.Left := 160;
    User.Top := 184;
    User.Width := 200;
    User.Text := Cfg.UserName;
    with TLabel.Create(F) do
    begin
      Parent := F;
      Left := 16;
      Top := 188;
      Caption := 'Utilisateur';
    end;
    Password := TEdit.Create(F);
    Password.Parent := F;
    Password.Left := 160;
    Password.Top := 216;
    Password.Width := 200;
    Password.Text := Cfg.Password;
    Password.PasswordChar := '*';
    with TLabel.Create(F) do
    begin
      Parent := F;
      Left := 16;
      Top := 220;
      Caption := 'Mot de passe';
    end;
    OkCreate := TButton.Create(F);
    OkCreate.Parent := F;
    OkCreate.Caption := 'Créer la base et importer';
    OkCreate.Left := 16;
    OkCreate.Top := 280;
    OkCreate.Width := 200;
    OkCreate.ModalResult := mrYes;
    OkExisting := TButton.Create(F);
    OkExisting.Parent := F;
    OkExisting.Caption := 'Utiliser une base existante';
    OkExisting.Left := 228;
    OkExisting.Top := 280;
    OkExisting.Width := 200;
    OkExisting.ModalResult := mrOk;
    Cancel := TButton.Create(F);
    Cancel.Parent := F;
    Cancel.Caption := 'Annuler';
    Cancel.Left := 440;
    Cancel.Top := 280;
    Cancel.Width := 100;
    Cancel.ModalResult := mrCancel;
    Choice := F.ShowModal;
    if Choice = mrCancel then
      Exit;
    Cfg.Host := Trim(Host.Text);
    Cfg.Port := StrToIntDef(Trim(Port.Text), 3050);
    Cfg.DatabasePath := Trim(Database.Text);
    Cfg.UserName := Trim(User.Text);
    Cfg.Password := Password.Text;
    Cfg.Charset := 'UTF8';
    if Cfg.FileName = '' then
      Cfg.FileName := DefaultConfigPath;
    if Cfg.DataRoot = '' then
      Cfg.DataRoot := DetectDataRoot(ExtractFilePath(Cfg.FileName));
    Cfg.SaveToFile;
    Session := TDbSession.Create(Cfg);
    try
      if Choice = mrYes then
        Session.CreateDatabase;
      Session.Connect;
      ApplyMigrations(Session);
      Session.Disconnect;
      Result := True;
    finally
      Session.Free;
    end;
  finally
    F.Free;
  end;
end;

end.
