unit uProfile;

{ Profil de génération : tous les réglages d'une demande, enregistrés dans un
  fichier INI pour être rejoués ou partagés. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, IniFiles, uModels;

procedure SaveProfile(const FileName: string; const Req: TBuildRequest; ResultCount: Integer;
  FromReference: Boolean);
{ Lève une exception si le fichier n'est pas un profil. }
procedure LoadProfile(const FileName: string; out Req: TBuildRequest; out ResultCount: Integer;
  out FromReference: Boolean);

implementation

const
  SECTION = 'generation';

function InvariantFormat: TFormatSettings;
begin
  Result := DefaultFormatSettings;
  Result.DecimalSeparator := '.';
  Result.ThousandSeparator := #0;
end;

procedure WriteNumber(Ini: TIniFile; const Key: string; Value: Double);
begin
  Ini.WriteString(SECTION, Key, FloatToStr(Value, InvariantFormat));
end;

function ReadNumber(Ini: TIniFile; const Key: string; Fallback: Double): Double;
begin
  Result := StrToFloatDef(Ini.ReadString(SECTION, Key, ''), Fallback, InvariantFormat);
end;

procedure SaveProfile(const FileName: string; const Req: TBuildRequest; ResultCount: Integer;
  FromReference: Boolean);
var
  Ini: TIniFile;
  I: Integer;
  Excluded: string;
begin
  { Le fichier est réécrit en entier : une ancienne clé ne doit pas survivre. }
  if FileExists(FileName) and not DeleteFile(FileName) then
    raise Exception.Create('Impossible de remplacer ' + FileName);
  Ini := TIniFile.Create(FileName);
  try
    Ini.WriteInteger(SECTION, 'version', 1);
    Ini.WriteString(SECTION, 'objective', Req.Objective);
    Ini.WriteBool(SECTION, 'from_reference', FromReference);
    Ini.WriteInteger(SECTION, 'result_count', ResultCount);
    WriteNumber(Ini, 'w_dps', Req.WDps);
    WriteNumber(Ini, 'w_tank', Req.WTank);
    WriteNumber(Ini, 'w_skill', Req.WSkill);
    WriteNumber(Ini, 'w_util', Req.WUtil);
    Ini.WriteBool(SECTION, 'use_watch', Req.UseWatch);
    Ini.WriteBool(SECTION, 'in_group', Req.InGroup);
    Ini.WriteBool(SECTION, 'best_weapon_mods', Req.UseBestWeaponMods);
    Ini.WriteString(SECTION, 'specialization', Req.Specialization);
    Ini.WriteString(SECTION, 'set', Req.RequireSetId);
    Ini.WriteInteger(SECTION, 'set_pieces', Req.RequireSetPieces);
    Ini.WriteString(SECTION, 'set2', Req.RequireSet2Id);
    Ini.WriteInteger(SECTION, 'set2_pieces', Req.RequireSet2Pieces);
    Ini.WriteString(SECTION, 'brand', Req.RequireBrandId);
    Ini.WriteInteger(SECTION, 'brand_pieces', Req.RequireBrandPieces);
    Ini.WriteString(SECTION, 'brand2', Req.RequireBrand2Id);
    Ini.WriteInteger(SECTION, 'brand2_pieces', Req.RequireBrand2Pieces);
    Ini.WriteBool(SECTION, 'require_exotic_gear', Req.RequireExoticGear);
    Ini.WriteBool(SECTION, 'require_exotic_weapon', Req.RequireExoticWeapon);
    Ini.WriteBool(SECTION, 'forbid_exotic_gear', Req.ForbidExoticGear);
    Ini.WriteBool(SECTION, 'forbid_exotic_weapon', Req.ForbidExoticWeapon);
    Ini.WriteBool(SECTION, 'forbid_named', Req.ForbidNamed);
    Ini.WriteInteger(SECTION, 'min_red', Req.MinRed);
    Ini.WriteInteger(SECTION, 'min_blue', Req.MinBlue);
    Ini.WriteInteger(SECTION, 'min_yellow', Req.MinYellow);
    WriteNumber(Ini, 'min_crit_chance', Req.MinCritChance);
    WriteNumber(Ini, 'min_crit_damage', Req.MinCritDamage);
    WriteNumber(Ini, 'min_armor', Req.MinArmor);
    WriteNumber(Ini, 'min_skill_tier', Req.MinSkillTier);
    Ini.WriteInteger(SECTION, 'headshot_cap', Req.HeadshotCapPct);
    Ini.WriteBool(SECTION, 'no_synergy', Req.NoSynergy);
    Ini.WriteInteger(SECTION, 'min_difference', Req.MinDifference);
    for I := 0 to 5 do
    begin
      Ini.WriteString(SECTION, 'locked_ref_' + IntToStr(I), Req.LockedRef[I]);
      Ini.WriteString(SECTION, 'talent_' + IntToStr(I), Req.RequiredTalent[I]);
    end;
    for I := 0 to 2 do
      Ini.WriteString(SECTION, 'locked_weapon_' + IntToStr(I), Req.LockedWeaponRef[I]);
    Ini.WriteString(SECTION, 'weapon_talent', Req.RequiredWeaponTalent);
    Ini.WriteString(SECTION, 'class_primary', Req.WeaponClass[0]);
    Ini.WriteString(SECTION, 'class_secondary', Req.WeaponClass[1]);
    Excluded := '';
    for I := 0 to High(Req.ExcludedRefs) do
    begin
      if Excluded <> '' then
        Excluded := Excluded + '|';
      Excluded := Excluded + Req.ExcludedRefs[I];
    end;
    Ini.WriteString(SECTION, 'excluded', Excluded);
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
end;

procedure LoadProfile(const FileName: string; out Req: TBuildRequest; out ResultCount: Integer;
  out FromReference: Boolean);
var
  Ini: TIniFile;
  I, P: Integer;
  Rest, Part: string;
begin
  Req := DefaultRequest;
  Ini := TIniFile.Create(FileName);
  try
    if Ini.ReadInteger(SECTION, 'version', 0) <> 1 then
      raise Exception.Create('Ce fichier n''est pas un profil de génération.');
    Req.Objective := Ini.ReadString(SECTION, 'objective', 'dps');
    FromReference := Ini.ReadBool(SECTION, 'from_reference', True);
    ResultCount := Ini.ReadInteger(SECTION, 'result_count', 5);
    Req.WDps := ReadNumber(Ini, 'w_dps', Req.WDps);
    Req.WTank := ReadNumber(Ini, 'w_tank', Req.WTank);
    Req.WSkill := ReadNumber(Ini, 'w_skill', Req.WSkill);
    Req.WUtil := ReadNumber(Ini, 'w_util', Req.WUtil);
    Req.UseWatch := Ini.ReadBool(SECTION, 'use_watch', True);
    Req.InGroup := Ini.ReadBool(SECTION, 'in_group', False);
    Req.UseBestWeaponMods := Ini.ReadBool(SECTION, 'best_weapon_mods', True);
    Req.Specialization := Ini.ReadString(SECTION, 'specialization', '');
    Req.RequireSetId := Ini.ReadString(SECTION, 'set', '');
    Req.RequireSetPieces := Ini.ReadInteger(SECTION, 'set_pieces', 0);
    Req.RequireSet2Id := Ini.ReadString(SECTION, 'set2', '');
    Req.RequireSet2Pieces := Ini.ReadInteger(SECTION, 'set2_pieces', 0);
    Req.RequireBrandId := Ini.ReadString(SECTION, 'brand', '');
    Req.RequireBrandPieces := Ini.ReadInteger(SECTION, 'brand_pieces', 1);
    Req.RequireBrand2Id := Ini.ReadString(SECTION, 'brand2', '');
    Req.RequireBrand2Pieces := Ini.ReadInteger(SECTION, 'brand2_pieces', 0);
    Req.RequireExoticGear := Ini.ReadBool(SECTION, 'require_exotic_gear', False);
    Req.RequireExoticWeapon := Ini.ReadBool(SECTION, 'require_exotic_weapon', False);
    Req.ForbidExoticGear := Ini.ReadBool(SECTION, 'forbid_exotic_gear', False);
    Req.ForbidExoticWeapon := Ini.ReadBool(SECTION, 'forbid_exotic_weapon', False);
    Req.ForbidNamed := Ini.ReadBool(SECTION, 'forbid_named', False);
    Req.MinRed := Ini.ReadInteger(SECTION, 'min_red', 0);
    Req.MinBlue := Ini.ReadInteger(SECTION, 'min_blue', 0);
    Req.MinYellow := Ini.ReadInteger(SECTION, 'min_yellow', 0);
    Req.MinCritChance := ReadNumber(Ini, 'min_crit_chance', 0);
    Req.MinCritDamage := ReadNumber(Ini, 'min_crit_damage', 0);
    Req.MinArmor := ReadNumber(Ini, 'min_armor', 0);
    Req.MinSkillTier := ReadNumber(Ini, 'min_skill_tier', 0);
    Req.HeadshotCapPct := Ini.ReadInteger(SECTION, 'headshot_cap', 0);
    Req.NoSynergy := Ini.ReadBool(SECTION, 'no_synergy', False);
    Req.MinDifference := Ini.ReadInteger(SECTION, 'min_difference', 0);
    for I := 0 to 5 do
    begin
      Req.LockedRef[I] := Ini.ReadString(SECTION, 'locked_ref_' + IntToStr(I), '');
      Req.RequiredTalent[I] := Ini.ReadString(SECTION, 'talent_' + IntToStr(I), '');
    end;
    for I := 0 to 2 do
      Req.LockedWeaponRef[I] := Ini.ReadString(SECTION, 'locked_weapon_' + IntToStr(I), '');
    Req.RequiredWeaponTalent := Ini.ReadString(SECTION, 'weapon_talent', '');
    Req.WeaponClass[0] := Ini.ReadString(SECTION, 'class_primary', '');
    Req.WeaponClass[1] := Ini.ReadString(SECTION, 'class_secondary', '');
    Rest := Ini.ReadString(SECTION, 'excluded', '');
    SetLength(Req.ExcludedRefs, 0);
    while Rest <> '' do
    begin
      P := Pos('|', Rest);
      if P = 0 then
        P := Length(Rest) + 1;
      Part := Trim(Copy(Rest, 1, P - 1));
      Delete(Rest, 1, P);
      if Part = '' then
        Continue;
      SetLength(Req.ExcludedRefs, Length(Req.ExcludedRefs) + 1);
      Req.ExcludedRefs[High(Req.ExcludedRefs)] := Part;
    end;
  finally
    Ini.Free;
  end;
end;

end.
