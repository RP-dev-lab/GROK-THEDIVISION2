unit uConfig;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, IniFiles;

type
  TAppConfig = class
  public
    FileName: string;
    Host: string;
    Port: Integer;
    DatabasePath: string;
    UserName: string;
    Password: string;
    Charset: string;
    PageSize: Integer;
    Theme: string;
    Language: string;
    DataRoot: string;
    GbakPath: string;
    constructor Create;
    procedure LoadFromFile(const AFile: string);
    procedure SaveToFile;
    function MigrationsDir: string;
    function ReferenceScript: string;
    function FrenchScript: string;
    function MetaBuildsScript: string;
  end;

function DetectDataRoot(const StartDir: string): string;
function DefaultConfigPath: string;

implementation

constructor TAppConfig.Create;
begin
  inherited Create;
  Host := 'localhost';
  Port := 3050;
  UserName := 'SYSDBA';
  Password := 'masterkey';
  Charset := 'UTF8';
  PageSize := 16384;
  Theme := 'standard';
  Language := 'fr';
  DatabasePath := '';
  GbakPath := '';
end;

function DetectDataRoot(const StartDir: string): string;
var
  Dir, Parent: string;
begin
  Dir := IncludeTrailingPathDelimiter(ExpandFileName(StartDir));
  repeat
    if FileExists(Dir + 'sql' + PathDelim + 'migrations' + PathDelim + '001_schema.sql') then
      Exit(Dir);
    Parent := ExpandFileName(Dir + '..');
    if Parent = ExcludeTrailingPathDelimiter(Dir) then
      Break;
    Dir := IncludeTrailingPathDelimiter(Parent);
  until False;
  Result := IncludeTrailingPathDelimiter(ExpandFileName(StartDir));
end;

function DefaultConfigPath: string;
var
  ExeDir, Root: string;
begin
  ExeDir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
  if FileExists(ExeDir + 'division2.ini') then
    Exit(ExeDir + 'division2.ini');
  Root := DetectDataRoot(ExeDir);
  if FileExists(Root + 'division2.ini') then
    Exit(Root + 'division2.ini');
  Result := Root + 'division2.ini';
end;

procedure TAppConfig.LoadFromFile(const AFile: string);
var
  Ini: TIniFile;
begin
  FileName := AFile;
  if not FileExists(AFile) then
  begin
    DataRoot := DetectDataRoot(ExtractFilePath(AFile));
    Exit;
  end;
  Ini := TIniFile.Create(AFile);
  try
    Host := Ini.ReadString('database', 'host', Host);
    Port := Ini.ReadInteger('database', 'port', Port);
    DatabasePath := Ini.ReadString('database', 'database', DatabasePath);
    UserName := Ini.ReadString('database', 'user', UserName);
    Password := Ini.ReadString('database', 'password', Password);
    Charset := Ini.ReadString('database', 'charset', Charset);
    PageSize := Ini.ReadInteger('database', 'page_size', PageSize);
    Theme := Ini.ReadString('ui', 'theme', Theme);
    Language := Ini.ReadString('ui', 'language', Language);
    DataRoot := Ini.ReadString('paths', 'root', '');
    GbakPath := Ini.ReadString('paths', 'gbak', '');
    if DataRoot = '' then
      DataRoot := DetectDataRoot(ExtractFilePath(AFile))
    else
      DataRoot := IncludeTrailingPathDelimiter(ExpandFileName(DataRoot));
  finally
    Ini.Free;
  end;
end;

procedure TAppConfig.SaveToFile;
var
  Ini: TIniFile;
begin
  if FileName = '' then
    FileName := DefaultConfigPath;
  ForceDirectories(ExtractFilePath(FileName));
  Ini := TIniFile.Create(FileName);
  try
    Ini.WriteString('database', 'host', Host);
    Ini.WriteInteger('database', 'port', Port);
    Ini.WriteString('database', 'database', DatabasePath);
    Ini.WriteString('database', 'user', UserName);
    Ini.WriteString('database', 'password', Password);
    Ini.WriteString('database', 'charset', Charset);
    Ini.WriteInteger('database', 'page_size', PageSize);
    Ini.WriteString('ui', 'theme', Theme);
    Ini.WriteString('ui', 'language', Language);
    Ini.WriteString('paths', 'root', DataRoot);
    Ini.WriteString('paths', 'gbak', GbakPath);
  finally
    Ini.Free;
  end;
end;

function TAppConfig.MigrationsDir: string;
begin
  Result := IncludeTrailingPathDelimiter(DataRoot) + 'sql' + PathDelim + 'migrations' + PathDelim;
end;

function TAppConfig.ReferenceScript: string;
begin
  Result := MigrationsDir + '002_reference.sql';
end;

function TAppConfig.FrenchScript: string;
begin
  Result := IncludeTrailingPathDelimiter(DataRoot) + 'sql' + PathDelim + 'seeds' +
    PathDelim + 'french_names.sql';
end;

function TAppConfig.MetaBuildsScript: string;
begin
  Result := IncludeTrailingPathDelimiter(DataRoot) + 'sql' + PathDelim + 'seeds' +
    PathDelim + 'meta_builds.sql';
end;

end.
