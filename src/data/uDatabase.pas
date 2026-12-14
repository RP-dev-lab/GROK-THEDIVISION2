unit uDatabase;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, sqldb, IBConnection, uConfig;

type
  TDbSession = class
  public
    Config: TAppConfig;
    Conn: TIBConnection;
    Tran: TSQLTransaction;
    constructor Create(AConfig: TAppConfig);
    destructor Destroy; override;
    procedure ApplyConnectionParams;
    procedure CreateDatabase;
    procedure Connect;
    procedure Disconnect;
    function Connected: Boolean;
    procedure Start;
    procedure Commit;
    procedure Rollback;
    function ServerVersion: string;
  end;

implementation

constructor TDbSession.Create(AConfig: TAppConfig);
begin
  inherited Create;
  Config := AConfig;
  Conn := TIBConnection.Create(nil);
  Tran := TSQLTransaction.Create(nil);
  Tran.Database := Conn;
  Conn.Transaction := Tran;
  Tran.Action := caRollback;
  ApplyConnectionParams;
end;

destructor TDbSession.Destroy;
begin
  if Conn.Connected then
    Conn.Connected := False;
  Tran.Free;
  Conn.Free;
  inherited Destroy;
end;

procedure TDbSession.ApplyConnectionParams;
begin
  Conn.HostName := Config.Host + '/' + IntToStr(Config.Port);
  Conn.DatabaseName := Config.DatabasePath;
  Conn.UserName := Config.UserName;
  Conn.Password := Config.Password;
  Conn.CharSet := Config.Charset;
  Conn.Dialect := 3;
  Conn.LoginPrompt := False;
  Conn.Params.Values['PAGE_SIZE'] := IntToStr(Config.PageSize);
end;

function IsLocalServer(const Host: string): Boolean;
var
  H: string;
begin
  H := LowerCase(Trim(Host));
  Result := (H = '') or (H = 'localhost') or (H = '127.0.0.1') or (H = '::1');
end;

procedure TDbSession.CreateDatabase;
var
  Dir: string;
begin
  if Trim(Config.DatabasePath) = '' then
    raise Exception.Create('Le chemin du fichier de base est vide.');
  { The Firebird server creates the file, but the folder must already exist.
    Only a local server uses a path on this machine. }
  if IsLocalServer(Config.Host) then
  begin
    Dir := ExtractFilePath(Config.DatabasePath);
    if (Dir <> '') and not DirectoryExists(Dir) then
      if not ForceDirectories(Dir) then
        raise Exception.Create('Impossible de créer le dossier de la base : ' + Dir);
  end;
  ApplyConnectionParams;
  if Conn.Connected then
    Conn.Connected := False;
  Conn.CreateDB;
end;

procedure TDbSession.Connect;
begin
  ApplyConnectionParams;
  if not Conn.Connected then
    Conn.Connected := True;
  if not Tran.Active then
    Tran.StartTransaction;
end;

procedure TDbSession.Disconnect;
begin
  if Tran.Active then
    Tran.Rollback;
  if Conn.Connected then
    Conn.Connected := False;
end;

function TDbSession.Connected: Boolean;
begin
  Result := Conn.Connected;
end;

procedure TDbSession.Start;
begin
  if not Conn.Connected then
    Connect
  else if not Tran.Active then
    Tran.StartTransaction;
end;

procedure TDbSession.Commit;
begin
  if Tran.Active then
    Tran.Commit;
end;

procedure TDbSession.Rollback;
begin
  if Tran.Active then
    Tran.Rollback;
end;

function TDbSession.ServerVersion: string;
begin
  Result := Conn.GetConnectionInfo(citServerVersion);
end;

end.
