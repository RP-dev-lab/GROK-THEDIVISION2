unit uMigrate;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, sqldb, uDatabase;

function ApplyMigrations(Session: TDbSession): Integer;
procedure ApplyFrenchNames(Session: TDbSession);
procedure ApplyMetaBuilds(Session: TDbSession);
procedure ReloadReference(Session: TDbSession);
function AppliedVersions(Session: TDbSession): string;

implementation

uses
  db, uSqlScript
  {$IFDEF WINDOWS}
  , Windows
  {$ENDIF}
  ;

const
  { Keep in sync with the revision written by sql/seeds/french_names.sql. }
  FrenchRevision = 'bddfr-dev-4';
  { Keep in sync with META_REVISION in tools/build_meta.py. }
  MetaRevision = 'meta-y8s4-1';

function ListScripts(const Dir: string): TStringList;
var
  Info: TSearchRec;
begin
  Result := TStringList.Create;
  Result.Sorted := True;
  if FindFirst(IncludeTrailingPathDelimiter(Dir) + '*.sql', faAnyFile, Info) = 0 then
  begin
    repeat
      Result.Add(Info.Name);
    until FindNext(Info) <> 0;
    SysUtils.FindClose(Info);
  end;
end;

function ScriptVersion(const Name: string): Integer;
var
  Digits: string;
  I: Integer;
begin
  Digits := '';
  for I := 1 to Length(Name) do
    if Name[I] in ['0'..'9'] then
      Digits := Digits + Name[I]
    else
      Break;
  if not TryStrToInt(Digits, Result) then
    Result := -1;
end;

{ Firebird on a French Windows install returns messages in CP_ACP (cp1252).
  The LCL shows strings as UTF-8, which turns accents into the wrong glyphs.
  Convert only database errors. Application messages are already UTF-8. }
function DbMessage(E: Exception): string;
{$IFDEF WINDOWS}
var
  Wide: UnicodeString;
  Raw: AnsiString;
  Len: Integer;
{$ENDIF}
begin
  Result := E.Message;
  {$IFDEF WINDOWS}
  if not (E is EDatabaseError) then
    Exit;
  Raw := E.Message;
  if Raw = '' then
    Exit;
  Len := MultiByteToWideChar(CP_ACP, 0, PAnsiChar(Raw), Length(Raw), nil, 0);
  if Len <= 0 then
    Exit;
  SetLength(Wide, Len);
  if MultiByteToWideChar(CP_ACP, 0, PAnsiChar(Raw), Length(Raw), PWideChar(Wide), Len) > 0 then
    Result := UTF8Encode(Wide);
  {$ENDIF}
end;

procedure ExecScript(Session: TDbSession; const FileName: string);
var
  Text: TStringList;
  Parts: TStringList;
  Q: TSQLQuery;
  I: Integer;
begin
  Text := TStringList.Create;
  Parts := nil;
  Q := TSQLQuery.Create(nil);
  try
    Text.LoadFromFile(FileName);
    Parts := SplitSqlScript(Text.Text);
    Q.Database := Session.Conn;
    Q.Transaction := Session.Tran;
    for I := 0 to Parts.Count - 1 do
    begin
      Q.SQL.Text := Parts[I];
      try
        Q.ExecSQL;
      except
        on E: Exception do
          raise Exception.CreateFmt('Erreur dans %s, instruction %d : %s%s---%s%s',
            [ExtractFileName(FileName), I + 1, DbMessage(E), LineEnding, LineEnding, Copy(Parts[I], 1, 400)]);
      end;
    end;
  finally
    Q.Free;
    Parts.Free;
    Text.Free;
  end;
end;

function VersionApplied(Session: TDbSession; Version: Integer): Boolean;
var
  Q: TSQLQuery;
begin
  Result := False;
  Q := TSQLQuery.Create(nil);
  try
    Q.Database := Session.Conn;
    Q.Transaction := Session.Tran;
    Q.SQL.Text := 'SELECT version FROM schema_migrations WHERE version = :v';
    Q.ParamByName('v').AsInteger := Version;
    Q.Open;
    Result := not Q.Eof;
    Q.Close;
  finally
    Q.Free;
  end;
end;

function ApplyMigrations(Session: TDbSession): Integer;
var
  Names: TStringList;
  I, Version: Integer;
  Path: string;
  Q: TSQLQuery;
  HaveTable: Boolean;
begin
  Result := 0;
  Session.Start;
  Names := ListScripts(Session.Config.MigrationsDir);
  Q := TSQLQuery.Create(nil);
  try
    Q.Database := Session.Conn;
    Q.Transaction := Session.Tran;
    Q.SQL.Text :=
      'SELECT COUNT(*) FROM rdb$relations WHERE rdb$relation_name = ''SCHEMA_MIGRATIONS''';
    Q.Open;
    HaveTable := Q.Fields[0].AsInteger > 0;
    Q.Close;
    for I := 0 to Names.Count - 1 do
    begin
      Version := ScriptVersion(Names[I]);
      if Version < 0 then
        Continue;
      if HaveTable and VersionApplied(Session, Version) then
        Continue;
      Path := IncludeTrailingPathDelimiter(Session.Config.MigrationsDir) + Names[I];
      ExecScript(Session, Path);
      { Firebird ne laisse pas le DML toucher une table créée dans la même
        transaction non validée. On valide le script, puis on enregistre la version. }
      Session.Commit;
      Session.Start;
      Q.Database := Session.Conn;
      Q.Transaction := Session.Tran;
      Q.SQL.Text :=
        'INSERT INTO schema_migrations (version, script_name) VALUES (:v, :n)';
      Q.ParamByName('v').AsInteger := Version;
      Q.ParamByName('n').AsString := Names[I];
      Q.ExecSQL;
      HaveTable := True;
      Inc(Result);
    end;
    Session.Commit;
    ApplyFrenchNames(Session);
    ApplyMetaBuilds(Session);
  finally
    Q.Free;
    Names.Free;
  end;
end;

{ Rejoue un script de données (seed) quand la révision notée dans ref_meta
  diffère de celle attendue par cette version de l'application. }
procedure ApplySeed(Session: TDbSession; const Path, MetaKey, Revision, Caption: string);
var
  Rev: string;
  Q: TSQLQuery;
begin
  if not FileExists(Path) then
    raise Exception.Create('Script ' + Caption + ' introuvable : ' + Path);
  Session.Start;
  Q := TSQLQuery.Create(nil);
  try
    try
      Q.Database := Session.Conn;
      Q.Transaction := Session.Tran;
      Q.SQL.Text := 'SELECT meta_value FROM ref_meta WHERE meta_key = :k';
      Q.ParamByName('k').AsString := MetaKey;
      Q.Open;
      if not Q.Eof then
        Rev := Q.Fields[0].AsString
      else
        Rev := '';
      Q.Close;
      if Rev = Revision then
      begin
        Session.Commit;
        Exit;
      end;
      ExecScript(Session, Path);
      Session.Commit;
    except
      Session.Rollback;
      raise;
    end;
  finally
    Q.Free;
  end;
end;

procedure ApplyFrenchNames(Session: TDbSession);
begin
  ApplySeed(Session, Session.Config.FrenchScript, 'french_names_rev', FrenchRevision,
    'des noms français');
end;

procedure ApplyMetaBuilds(Session: TDbSession);
begin
  ApplySeed(Session, Session.Config.MetaBuildsScript, 'meta_builds_rev', MetaRevision,
    'des builds méta');
end;

procedure ReloadReference(Session: TDbSession);
begin
  if not FileExists(Session.Config.ReferenceScript) then
    raise Exception.Create('Script de référence introuvable : ' + Session.Config.ReferenceScript);
  Session.Start;
  try
    ExecScript(Session, Session.Config.ReferenceScript);
    Session.Commit;
  except
    Session.Rollback;
    raise;
  end;
  { 002 efface ref_* (donc les noms français) puis réinsère l'anglais. }
  ApplyFrenchNames(Session);
end;

function AppliedVersions(Session: TDbSession): string;
var
  Q: TSQLQuery;
begin
  Result := '';
  Session.Start;
  Q := TSQLQuery.Create(nil);
  try
    Q.Database := Session.Conn;
    Q.Transaction := Session.Tran;
    Q.SQL.Text := 'SELECT version, script_name FROM schema_migrations ORDER BY version';
    Q.Open;
    while not Q.Eof do
    begin
      if Result <> '' then
        Result := Result + ', ';
      Result := Result + Q.Fields[0].AsString + ' ' + Q.Fields[1].AsString;
      Q.Next;
    end;
    Q.Close;
    Session.Commit;
  finally
    Q.Free;
  end;
end;

end.
