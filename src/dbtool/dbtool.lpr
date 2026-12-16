program dbtool;

{$mode objfpc}{$H+}

uses
  SysUtils, Classes, uConfig, uDatabase, uMigrate, uRepo, uCatalog, uModels,
  uScoring, uOptimizer, uTargetPool;

procedure Usage;
begin
  Writeln('dbtool --config=fichier.ini --create');
  Writeln('dbtool --config=fichier.ini --migrate');
  Writeln('dbtool --config=fichier.ini --counts');
  Writeln('dbtool --config=fichier.ini --reload-reference');
  Writeln('dbtool --config=fichier.ini --self-check');
end;

function OptValue(const Key: string): string;
var
  I: Integer;
  A: string;
begin
  Result := '';
  for I := 1 to ParamCount do
  begin
    A := ParamStr(I);
    if (A = Key) or (Copy(A, 1, Length(Key) + 1) = Key + '=') then
    begin
      if Pos('=', A) > 0 then
        Result := Copy(A, Pos('=', A) + 1, MaxInt)
      else
        Result := '1';
      Exit;
    end;
  end;
end;

function HasOpt(const Key: string): Boolean;
begin
  Result := OptValue(Key) <> '';
end;

var
  Cfg: TAppConfig;
  Session: TDbSession;
  Cat: TCatalog;
  Req: TBuildRequest;
  Pool: TItemArray;
  Found: TOptResultArray;
  Applied: Integer;
  GearN, WeaponN: Integer;
begin
  if (ParamCount = 0) or HasOpt('--help') then
  begin
    Usage;
    Halt(0);
  end;
  Cfg := TAppConfig.Create;
  Session := nil;
  Cat := nil;
  try
    if OptValue('--config') = '' then
      Cfg.LoadFromFile(DefaultConfigPath)
    else
      Cfg.LoadFromFile(OptValue('--config'));
    if Cfg.DataRoot = '' then
      Cfg.DataRoot := DetectDataRoot(GetCurrentDir);
    Session := TDbSession.Create(Cfg);
    if HasOpt('--create') then
    begin
      Session.CreateDatabase;
      Writeln('Base créée : ', Cfg.DatabasePath);
    end;
    Session.Connect;
    Writeln('Connecté. Client ', Session.Conn.DatabaseName);
    if HasOpt('--migrate') or HasOpt('--self-check') or HasOpt('--create') then
    begin
      Applied := ApplyMigrations(Session);
      Writeln('Migrations appliquées : ', Applied);
      Writeln(AppliedVersions(Session));
    end;
    if HasOpt('--reload-reference') then
    begin
      ReloadReference(Session);
      Writeln('Référence rechargée.');
    end;
    if HasOpt('--counts') or HasOpt('--self-check') then
    begin
      GearN := CountOf(Session, 'ref_gear');
      WeaponN := CountOf(Session, 'ref_weapons');
      Writeln('Pièces ', GearN, ', armes ', WeaponN, ', marques ', CountOf(Session, 'ref_brands'),
        ', ensembles ', CountOf(Session, 'ref_gear_sets'), ', talents ', CountOf(Session, 'ref_talents'));
      Writeln(MetaValue(Session, 'source_note'));
      if HasOpt('--self-check') then
      begin
        if (GearN < 400) or (WeaponN < 200) then
        begin
          Writeln('Couverture insuffisante.');
          Halt(2);
        end;
        Cat := LoadCatalog(Session);
        Writeln('Catalogue en mémoire : ', Length(Cat.Gear), ' pièces, ', Length(Cat.Weapons), ' armes.');
        Req := DefaultRequest;
        Req.Objective := 'dps';
        Req.UseWatch := True;
        Req.UseBestWeaponMods := False;
        Pool := BuildTargetPool(Cat, Req);
        Found := Optimize(Cat, Pool, Req, 1, nil);
        if Length(Found) = 0 then
        begin
          Writeln('Le générateur n''a renvoyé aucun build.');
          Halt(3);
        end;
        Writeln('Build cible DPS, score ', FormatFloat('0.00', Found[0].Score.Total),
          ', DPS soutenu ', FormatFloat('0', Found[0].Score.SustainDps));
        if Found[0].Loadout.Filled[GS_CHEST] then
          Writeln('  Gilet : ', Found[0].Loadout.Slots[GS_CHEST].Name);
        if Found[0].Loadout.Filled[GS_BACKPACK] then
          Writeln('  Sac : ', Found[0].Loadout.Slots[GS_BACKPACK].Name);
        if Found[0].Loadout.HasPrimary then
          Writeln('  Arme : ', Found[0].Loadout.Primary.Name);
        Writeln('Auto-contrôle réussi.');
      end;
    end;
  except
    on E: Exception do
    begin
      Writeln('ERREUR : ', E.Message);
      Halt(1);
    end;
  end;
  Cat.Free;
  Session.Free;
  Cfg.Free;
end.
