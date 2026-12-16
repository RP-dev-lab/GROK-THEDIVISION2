unit uModels;

{$mode objfpc}{$H+}

interface

uses
  SysUtils;

const
  GS_MASK = 0;
  GS_CHEST = 1;
  GS_BACKPACK = 2;
  GS_GLOVES = 3;
  GS_HOLSTER = 4;
  GS_KNEES = 5;
  GEAR_SLOT_COUNT = 6;

  GEAR_SLOT_IDS: array[0..5] of string = (
    'mask', 'chest', 'backpack', 'gloves', 'holster', 'knees');

type
  TSlotSpec = record
    Kind: string;
    Index: Integer;
    Spec: string;
  end;

  TRoll = record
    SlotKind: string;
    SlotIndex: Integer;
    AttributeId: string;
    StatId: string;
    Value: Double;
    IsPercent: Boolean;
  end;

  TItem = record
    Uid: Integer;
    RefId: string;
    Name: string;
    NameFr: string;
    Kind: string;
    Slot: string;
    BrandId: string;
    BrandName: string;
    BrandNameFr: string;
    SetId: string;
    SetName: string;
    SetNameFr: string;
    IsNamed: Boolean;
    IsExotic: Boolean;
    Talent: string;
    WeaponClass: string;
    SlotType: string;
    BaseDamage: Double;
    Rpm: Double;
    Mag: Double;
    ReloadTime: Double;
    BaseHsd: Double;
    Quantity: Integer;
    Favourite: Boolean;
    Notes: string;
    RecalSlot: string;
    Rolls: array of TRoll;
    Specs: array of TSlotSpec;
  end;

  TLoadout = record
    Slots: array[0..5] of TItem;
    Filled: array[0..5] of Boolean;
    Primary: TItem;
    Secondary: TItem;
    Sidearm: TItem;
    HasPrimary: Boolean;
    HasSecondary: Boolean;
    HasSidearm: Boolean;
    Specialization: string;
    Skill1: string;
    Skill2: string;
  end;

  TBrand = record
    Id: string;
    Name: string;
    NameFr: string;
    DefaultCore: string;
  end;

  TGearSetInfo = record
    Id: string;
    Name: string;
    NameFr: string;
    DefaultCore: string;
    Talent4: string;
  end;

  TBonus = record
    OwnerKind: string;
    OwnerId: string;
    Pieces: Integer;
    StatId: string;
    Amount: Double;
    IsPercent: Boolean;
    TalentName: string;
  end;

  TTalentInfo = record
    Id: string;
    Name: string;
    Kind: string;
    Compatibility: string;
    DescriptionEn: string;
    DescriptionFr: string;
    NameFr: string;
    DescriptionLocFr: string;
  end;

  TTalentEffect = record
    TalentName: string;
    EffectId: string;
    Bucket: string;
    StatId: string;
    Amount: Double;
    Uptime: Double;
    RequiresAlly: Boolean;
  end;

  TTalentModifier = record
    SourceTalent: string;
    TargetEffectId: string;
    ScaleAmount: Double;
    ScaleUptime: Double;
  end;

  TAttributeInfo = record
    Id: string;
    StatId: string;
    RangeMin: Double;
    RangeMax: Double;
    IsPercent: Boolean;
    Compatibility: string;
    Category: string;
  end;

  TStatInfo = record
    Id: string;
    NameEn: string;
    NameFr: string;
  end;

  TGearModInfo = record
    Id: string;
    StatId: string;
    RangeMin: Double;
    RangeMax: Double;
    IsPercent: Boolean;
    Category: string;
  end;

  TWeaponModInfo = record
    Id: string;
    Name: string;
    NameFr: string;
    Category: string;
    Compatibility: string;
    StatId: string;
    Amount: Double;
    IsPercent: Boolean;
  end;

  TSkillInfo = record
    Id: string;
    Name: string;
    NameFr: string;
    Family: string;
  end;

  TSpecInfo = record
    Id: string;
    Name: string;
    Note: string;
  end;

  TSpecNode = record
    SpecId: string;
    Name: string;
    NodeType: string;
    ParentName: string;
    Description: string;
    MaxTier: Integer;
  end;

  TSpecPassive = record
    SpecId: string;
    StatId: string;
    Amount: Double;
    IsPercent: Boolean;
  end;

  TAugmentInfo = record
    Id: string;
    Name: string;
    Description: string;
    MinValue: Double;
    MaxValue: Double;
    IsPercent: Boolean;
  end;

  TBuildRequest = record
    Objective: string;
    WDps: Double;
    WTank: Double;
    WSkill: Double;
    WUtil: Double;
    UseWatch: Boolean;
    InGroup: Boolean;
    UseBestWeaponMods: Boolean;
    Specialization: string;
    RequireSetId: string;
    RequireBrandId: string;
    RequireBrandPieces: Integer;
    RequireExoticGear: Boolean;
    RequireExoticWeapon: Boolean;
    MinRed: Integer;
    MinBlue: Integer;
    MinYellow: Integer;
    LockedUid: array[0..5] of Integer;
    LockedRef: array[0..5] of string;
    { Réglages fins. La valeur zéro (ou vide) signifie toujours « pas de contrainte ». }
    LockedWeaponRef: array[0..2] of string;        { principale, secondaire, poing }
    RequiredTalent: array[0..5] of string;         { par emplacement d'armure }
    RequiredWeaponTalent: string;                  { arme principale }
    WeaponClass: array[0..1] of string;            { principale, secondaire }
    ExcludedRefs: array of string;
    ForbidExoticGear: Boolean;
    ForbidExoticWeapon: Boolean;
    ForbidNamed: Boolean;
    RequireSetPieces: Integer;                     { 0 = 4 pièces }
    RequireSet2Id: string;
    RequireSet2Pieces: Integer;                    { 0 = 2 pièces }
    RequireBrand2Id: string;
    RequireBrand2Pieces: Integer;                  { 0 = 1 pièce }
    MinCritChance: Double;
    MinCritDamage: Double;
    MinArmor: Double;
    MinSkillTier: Double;
    HeadshotCapPct: Integer;                       { 0 = taux par classe d'arme }
    NoSynergy: Boolean;
    MinDifference: Integer;                        { pièces différentes entre deux résultats }
  end;

  TScore = record
    Total: Double;
    DpsPart: Double;
    TankPart: Double;
    SkillPart: Double;
    UtilPart: Double;
    SustainDps: Double;
    BurstDps: Double;
    WeaponDamage: Double;
    CritChance: Double;
    CritDamage: Double;
    Headshot: Double;
    Armor: Double;
    SkillTier: Double;
    RedCores: Integer;
    BlueCores: Integer;
    YellowCores: Integer;
    AmpFactor: Double;
    Lines: array of string;
    ActiveTalents: array of string;
    { Contexte de synergie (voir uSynergy) : sources codées 1 statut, 2 marquage,
      4 armure supplémentaire. }
    SynEnabled: Boolean;
    SynCritChance: Double;
    SynSkillTier: Double;
    SynSources: Integer;
  end;

  TDominance = record
    WorseUid: Integer;
    BetterUid: Integer;
    Reason: string;
  end;

  TItemArray = array of TItem;
  TDominanceArray = array of TDominance;

  TRecalHint = record
    HasHint: Boolean;
    SlotKind: string;
    SlotIndex: Integer;
    FromAttribute: string;
    FromStat: string;
    ToAttribute: string;
    ToStat: string;
    ToValue: Double;
    ToIsPercent: Boolean;
    Note: string;
  end;

function EmptyItem: TItem;
function EmptyLoadout: TLoadout;
function DefaultRequest: TBuildRequest;
function GearSlotIndex(const Slot: string): Integer;
function FrSlot(const Slot: string): string;
function FrClass(const WeaponClass: string): string;
function ClassDamageStat(const WeaponClass: string): string;
function HasToken(const List, Token: string): Boolean;
function TryParseNumber(const Raw: string; out Value: Double; out IsPercent: Boolean): Boolean;
procedure ParseSlotSpec(const Spec: string; out Mode, Ident: string;
  out HasValue: Boolean; out Value: Double; out ValueIsPercent: Boolean;
  out Exclusions: string);
function ExclusionListed(const Exclusions, AttributeId: string): Boolean;
function ItemSignature(const It: TItem): string;
{ True when Needle is empty or found in the English name or the French name. }
function NameMatches(const Needle, En, Fr: string): Boolean;

implementation

function EmptyItem: TItem;
begin
  Result := Default(TItem);
  Result.Quantity := 1;
end;

function NameMatches(const Needle, En, Fr: string): Boolean;
var
  N: string;
begin
  N := LowerCase(Trim(Needle));
  if N = '' then
    Exit(True);
  Result := (Pos(N, LowerCase(En)) > 0) or
    ((Fr <> '') and (Pos(N, LowerCase(Fr)) > 0));
end;

function EmptyLoadout: TLoadout;
var
  I: Integer;
begin
  Result := Default(TLoadout);
  for I := 0 to 5 do
    Result.Filled[I] := False;
end;

function DefaultRequest: TBuildRequest;
begin
  Result := Default(TBuildRequest);
  Result.Objective := 'dps';
  Result.WDps := 1;
  Result.WTank := 0.05;
  Result.WSkill := 0.05;
  Result.WUtil := 0.05;
  Result.UseWatch := True;
  Result.InGroup := False;
  Result.UseBestWeaponMods := True;
  Result.RequireBrandPieces := 1;
end;

function GearSlotIndex(const Slot: string): Integer;
var
  I: Integer;
begin
  for I := 0 to 5 do
    if SameText(GEAR_SLOT_IDS[I], Slot) then
      Exit(I);
  Result := -1;
end;

function FrSlot(const Slot: string): string;
begin
  if SameText(Slot, 'mask') then Exit('Masque');
  if SameText(Slot, 'chest') then Exit('Gilet');
  if SameText(Slot, 'backpack') then Exit('Sac à dos');
  if SameText(Slot, 'gloves') then Exit('Gants');
  if SameText(Slot, 'holster') then Exit('Holster');
  if SameText(Slot, 'knees') then Exit('Genouillères');
  if SameText(Slot, 'primary') then Exit('Arme principale');
  if SameText(Slot, 'secondary') then Exit('Arme secondaire');
  if SameText(Slot, 'sidearm') then Exit('Arme de poing');
  Result := Slot;
end;

function FrClass(const WeaponClass: string): string;
begin
  if WeaponClass = 'assault-rifle' then Exit('Fusil d''assaut');
  if WeaponClass = 'lmg' then Exit('Mitrailleuse');
  if WeaponClass = 'smg' then Exit('Pistolet-mitrailleur');
  if WeaponClass = 'rifle' then Exit('Fusil');
  if WeaponClass = 'marksman-rifle' then Exit('Fusil de précision');
  if WeaponClass = 'shotgun' then Exit('Fusil à pompe');
  if WeaponClass = 'pistol' then Exit('Pistolet');
  Result := WeaponClass;
end;

function ClassDamageStat(const WeaponClass: string): string;
begin
  Result := WeaponClass + '-damage';
end;

function HasToken(const List, Token: string): Boolean;
var
  Rest, Part: string;
  P: Integer;
begin
  Rest := List;
  Result := False;
  while Rest <> '' do
  begin
    P := Pos('|', Rest);
    if P = 0 then
    begin
      Part := Trim(Rest);
      Rest := '';
    end
    else
    begin
      Part := Trim(Copy(Rest, 1, P - 1));
      Delete(Rest, 1, P);
    end;
    if SameText(Part, Token) then
      Exit(True);
  end;
end;

function TryParseNumber(const Raw: string; out Value: Double; out IsPercent: Boolean): Boolean;
var
  S: string;
  Fmt: TFormatSettings;
begin
  S := Trim(Raw);
  IsPercent := False;
  if S = '' then
    Exit(False);
  if S[Length(S)] = '%' then
  begin
    IsPercent := True;
    SetLength(S, Length(S) - 1);
  end;
  { Le point et la virgule sont acceptés quel que soit le réglage de Windows :
    les données utilisent le point, un Windows français saisit la virgule. }
  Fmt := DefaultFormatSettings;
  Fmt.DecimalSeparator := '.';
  Fmt.ThousandSeparator := #0;
  S := StringReplace(S, ',', '.', [rfReplaceAll]);
  Result := TryStrToFloat(S, Value, Fmt);
end;

procedure ParseSlotSpec(const Spec: string; out Mode, Ident: string;
  out HasValue: Boolean; out Value: Double; out ValueIsPercent: Boolean;
  out Exclusions: string);
var
  Body, Token, Rest, Last, Head: string;
  P: Integer;
  DummyPct: Boolean;
  DummyVal: Double;
begin
  Mode := '';
  Ident := '';
  HasValue := False;
  Value := 0;
  ValueIsPercent := False;
  Exclusions := '';
  if Pos('type:', LowerCase(Spec)) = 1 then
  begin
    Mode := 'type';
    Body := Copy(Spec, 6, MaxInt);
    Rest := Body;
    Ident := '';
    while Rest <> '' do
    begin
      P := Pos('|', Rest);
      if P = 0 then
      begin
        Token := Trim(Rest);
        Rest := '';
      end
      else
      begin
        Token := Trim(Copy(Rest, 1, P - 1));
        Delete(Rest, 1, P);
      end;
      if Token = '' then
        Continue;
      if (Token[1] = '!') then
      begin
        if Exclusions <> '' then
          Exclusions := Exclusions + '|';
        Exclusions := Exclusions + Copy(Token, 2, MaxInt);
      end
      else if Ident = '' then
        Ident := Token;
    end;
  end
  else if Pos('fixed:', LowerCase(Spec)) = 1 then
  begin
    Mode := 'fixed';
    Body := Copy(Spec, 7, MaxInt);
    P := LastDelimiter(':', Body);
    if (P > 1) and TryParseNumber(Copy(Body, P + 1, MaxInt), DummyVal, DummyPct) then
    begin
      Head := Copy(Body, 1, P - 1);
      Last := Copy(Body, P + 1, MaxInt);
      { Attribute ids never contain spaces. Talent names might contain a colon rarely. }
      if (Pos(' ', Head) = 0) and TryParseNumber(Last, Value, ValueIsPercent) then
      begin
        Ident := Head;
        HasValue := True;
        Exit;
      end;
    end;
    Ident := Body;
  end
  else
  begin
    Mode := 'raw';
    Ident := Spec;
  end;
end;

function ExclusionListed(const Exclusions, AttributeId: string): Boolean;
begin
  Result := HasToken(Exclusions, AttributeId);
end;

function ItemSignature(const It: TItem): string;
begin
  Result := It.RefId + '#' + IntToStr(It.Uid);
end;

end.
