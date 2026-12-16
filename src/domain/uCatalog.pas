unit uCatalog;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, uModels;

type
  TAttributeArray = array of TAttributeInfo;

  TEffectBag = class
    Items: array of TTalentEffect;
  end;

  TModBag = class
    Items: array of TTalentModifier;
  end;

  TBonusBag = class
    Items: array of TBonus;
  end;

  TCatalog = class
  public
    SourceNote: string;
    Stats: array of TStatInfo;
    Attributes: array of TAttributeInfo;
    Brands: array of TBrand;
    Sets: array of TGearSetInfo;
    Bonuses: array of TBonus;
    Talents: array of TTalentInfo;
    Effects: array of TTalentEffect;
    Modifiers: array of TTalentModifier;
    Gear: array of TItem;
    Weapons: array of TItem;
    GearMods: array of TGearModInfo;
    WeaponMods: array of TWeaponModInfo;
    Skills: array of TSkillInfo;
    Specs: array of TSpecInfo;
    SpecNodes: array of TSpecNode;
    SpecPassives: array of TSpecPassive;
    Augments: array of TAugmentInfo;
    { '' or 'en' shows English names. 'fr' shows name_fr when it is not empty. }
    Lang: string;
    { Meilleur mod d'arme déjà trouvé par le score, par type d'emplacement et
      pondération. Vidé à chaque changement du catalogue. }
    ModChoices: TStringList;
    constructor Create;
    destructor Destroy; override;
    procedure AddStat(const S: TStatInfo);
    procedure AddAttribute(const A: TAttributeInfo);
    procedure AddBrand(const B: TBrand);
    procedure AddSet(const S: TGearSetInfo);
    procedure AddBonus(const B: TBonus);
    procedure AddTalent(const T: TTalentInfo);
    procedure AddEffect(const E: TTalentEffect);
    procedure AddModifier(const M: TTalentModifier);
    procedure AddGear(const It: TItem);
    procedure AddWeapon(const It: TItem);
    procedure AddGearMod(const M: TGearModInfo);
    procedure AddWeaponMod(const M: TWeaponModInfo);
    procedure AddSkill(const S: TSkillInfo);
    procedure AddSpec(const S: TSpecInfo);
    procedure AddSpecNode(const N: TSpecNode);
    procedure AddSpecPassive(const P: TSpecPassive);
    procedure AddAugment(const A: TAugmentInfo);
    procedure Seal;
    function StatFr(const StatId: string): string;
    function Localized(const En, Fr: string): string;
    function StatCaption(const StatId: string): string;
    function TalentCaption(const EnglishName: string): string;
    function BrandById(const Id: string): TBrand;
    function SetById(const Id: string): TGearSetInfo;
    function AttributeById(const Id: string): TAttributeInfo;
    function GearModById(const Id: string): TGearModInfo;
    { Complète StatId et IsPercent d'un jet à partir de son identifiant :
      attribut, mod d'équipement ou mod d'arme. }
    procedure ResolveRoll(var Roll: TRoll);
    function FindGear(const RefId: string): Integer;
    function FindWeapon(const RefId: string): Integer;
    function BonusesOf(const OwnerKind, OwnerId: string): TBonusBag;
    function EffectsOf(const TalentName: string): TEffectBag;
    function ModifiersOf(const TalentName: string): TModBag;
    function TalentByName(const Name: string): TTalentInfo;
    function AttributesMatching(const CompatSlug, Exclusions: string): TAttributeArray;
  private
    FSealed: Boolean;
    FStatIndex: TStringList;
    FBrandIndex: TStringList;
    FSetIndex: TStringList;
    FAttrIndex: TStringList;
    FGearIndex: TStringList;
    FWeaponIndex: TStringList;
    FTalentIndex: TStringList;
    FBonusIndex: TStringList;
    FEffectIndex: TStringList;
    FModIndex: TStringList;
    procedure Invalidate;
    procedure Ensure;
    procedure FreeMap(Map: TStringList);
  end;

implementation

constructor TCatalog.Create;
begin
  inherited Create;
  ModChoices := TStringList.Create;
  ModChoices.Sorted := True;
  FStatIndex := TStringList.Create;
  FBrandIndex := TStringList.Create;
  FSetIndex := TStringList.Create;
  FAttrIndex := TStringList.Create;
  FGearIndex := TStringList.Create;
  FWeaponIndex := TStringList.Create;
  FTalentIndex := TStringList.Create;
  FBonusIndex := TStringList.Create;
  FEffectIndex := TStringList.Create;
  FModIndex := TStringList.Create;
  FStatIndex.Sorted := True;
  FBrandIndex.Sorted := True;
  FSetIndex.Sorted := True;
  FAttrIndex.Sorted := True;
  FGearIndex.Sorted := True;
  FWeaponIndex.Sorted := True;
  FTalentIndex.Sorted := True;
  FBonusIndex.Sorted := True;
  FEffectIndex.Sorted := True;
  FModIndex.Sorted := True;
  FStatIndex.Duplicates := dupIgnore;
  FBrandIndex.Duplicates := dupIgnore;
  FSetIndex.Duplicates := dupIgnore;
  FAttrIndex.Duplicates := dupIgnore;
  FGearIndex.Duplicates := dupIgnore;
  FWeaponIndex.Duplicates := dupIgnore;
  FTalentIndex.Duplicates := dupIgnore;
end;

procedure TCatalog.FreeMap(Map: TStringList);
var
  I: Integer;
begin
  if Map = nil then
    Exit;
  for I := 0 to Map.Count - 1 do
    Map.Objects[I].Free;
  Map.Free;
end;

destructor TCatalog.Destroy;
begin
  FreeMap(FBonusIndex);
  FreeMap(FEffectIndex);
  FreeMap(FModIndex);
  ModChoices.Free;
  FStatIndex.Free;
  FBrandIndex.Free;
  FSetIndex.Free;
  FAttrIndex.Free;
  FGearIndex.Free;
  FWeaponIndex.Free;
  FTalentIndex.Free;
  inherited Destroy;
end;

procedure TCatalog.Invalidate;
begin
  FSealed := False;
  ModChoices.Clear;
end;

procedure TCatalog.AddStat(const S: TStatInfo);
begin
  SetLength(Stats, Length(Stats) + 1);
  Stats[High(Stats)] := S;
  Invalidate;
end;

procedure TCatalog.AddAttribute(const A: TAttributeInfo);
begin
  SetLength(Attributes, Length(Attributes) + 1);
  Attributes[High(Attributes)] := A;
  Invalidate;
end;

procedure TCatalog.AddBrand(const B: TBrand);
begin
  SetLength(Brands, Length(Brands) + 1);
  Brands[High(Brands)] := B;
  Invalidate;
end;

procedure TCatalog.AddSet(const S: TGearSetInfo);
begin
  SetLength(Sets, Length(Sets) + 1);
  Sets[High(Sets)] := S;
  Invalidate;
end;

procedure TCatalog.AddBonus(const B: TBonus);
begin
  SetLength(Bonuses, Length(Bonuses) + 1);
  Bonuses[High(Bonuses)] := B;
  Invalidate;
end;

procedure TCatalog.AddTalent(const T: TTalentInfo);
begin
  SetLength(Talents, Length(Talents) + 1);
  Talents[High(Talents)] := T;
  Invalidate;
end;

procedure TCatalog.AddEffect(const E: TTalentEffect);
begin
  SetLength(Effects, Length(Effects) + 1);
  Effects[High(Effects)] := E;
  Invalidate;
end;

procedure TCatalog.AddModifier(const M: TTalentModifier);
begin
  SetLength(Modifiers, Length(Modifiers) + 1);
  Modifiers[High(Modifiers)] := M;
  Invalidate;
end;

procedure TCatalog.AddGear(const It: TItem);
begin
  SetLength(Gear, Length(Gear) + 1);
  Gear[High(Gear)] := It;
  Invalidate;
end;

procedure TCatalog.AddWeapon(const It: TItem);
begin
  SetLength(Weapons, Length(Weapons) + 1);
  Weapons[High(Weapons)] := It;
  Invalidate;
end;

procedure TCatalog.AddGearMod(const M: TGearModInfo);
begin
  SetLength(GearMods, Length(GearMods) + 1);
  GearMods[High(GearMods)] := M;
  Invalidate;
end;

procedure TCatalog.AddWeaponMod(const M: TWeaponModInfo);
begin
  SetLength(WeaponMods, Length(WeaponMods) + 1);
  WeaponMods[High(WeaponMods)] := M;
  Invalidate;
end;

procedure TCatalog.AddSkill(const S: TSkillInfo);
begin
  SetLength(Skills, Length(Skills) + 1);
  Skills[High(Skills)] := S;
end;

procedure TCatalog.AddSpec(const S: TSpecInfo);
begin
  SetLength(Specs, Length(Specs) + 1);
  Specs[High(Specs)] := S;
end;

procedure TCatalog.AddSpecNode(const N: TSpecNode);
begin
  SetLength(SpecNodes, Length(SpecNodes) + 1);
  SpecNodes[High(SpecNodes)] := N;
end;

procedure TCatalog.AddSpecPassive(const P: TSpecPassive);
begin
  SetLength(SpecPassives, Length(SpecPassives) + 1);
  SpecPassives[High(SpecPassives)] := P;
end;

procedure TCatalog.AddAugment(const A: TAugmentInfo);
begin
  SetLength(Augments, Length(Augments) + 1);
  Augments[High(Augments)] := A;
end;

procedure TCatalog.Seal;
var
  I, Idx: Integer;
  BagE: TEffectBag;
  BagM: TModBag;
  BagB: TBonusBag;
  Key: string;
begin
  FStatIndex.Clear;
  FBrandIndex.Clear;
  FSetIndex.Clear;
  FAttrIndex.Clear;
  FGearIndex.Clear;
  FWeaponIndex.Clear;
  FTalentIndex.Clear;
  for I := 0 to FBonusIndex.Count - 1 do
    FBonusIndex.Objects[I].Free;
  for I := 0 to FEffectIndex.Count - 1 do
    FEffectIndex.Objects[I].Free;
  for I := 0 to FModIndex.Count - 1 do
    FModIndex.Objects[I].Free;
  FBonusIndex.Clear;
  FEffectIndex.Clear;
  FModIndex.Clear;

  for I := 0 to High(Stats) do
    FStatIndex.AddObject(Stats[I].Id, TObject(PtrInt(I)));
  for I := 0 to High(Brands) do
    FBrandIndex.AddObject(Brands[I].Id, TObject(PtrInt(I)));
  for I := 0 to High(Sets) do
    FSetIndex.AddObject(Sets[I].Id, TObject(PtrInt(I)));
  for I := 0 to High(Attributes) do
    FAttrIndex.AddObject(Attributes[I].Id, TObject(PtrInt(I)));
  for I := 0 to High(Gear) do
    FGearIndex.AddObject(Gear[I].RefId, TObject(PtrInt(I)));
  for I := 0 to High(Weapons) do
    FWeaponIndex.AddObject(Weapons[I].RefId, TObject(PtrInt(I)));
  for I := 0 to High(Talents) do
    FTalentIndex.AddObject(Talents[I].Name, TObject(PtrInt(I)));

  for I := 0 to High(Bonuses) do
  begin
    Key := Bonuses[I].OwnerKind + '|' + Bonuses[I].OwnerId;
    Idx := FBonusIndex.IndexOf(Key);
    if Idx < 0 then
    begin
      BagB := TBonusBag.Create;
      FBonusIndex.AddObject(Key, BagB);
    end
    else
      BagB := TBonusBag(FBonusIndex.Objects[Idx]);
    SetLength(BagB.Items, Length(BagB.Items) + 1);
    BagB.Items[High(BagB.Items)] := Bonuses[I];
  end;

  for I := 0 to High(Effects) do
  begin
    Idx := FEffectIndex.IndexOf(Effects[I].TalentName);
    if Idx < 0 then
    begin
      BagE := TEffectBag.Create;
      FEffectIndex.AddObject(Effects[I].TalentName, BagE);
    end
    else
      BagE := TEffectBag(FEffectIndex.Objects[Idx]);
    SetLength(BagE.Items, Length(BagE.Items) + 1);
    BagE.Items[High(BagE.Items)] := Effects[I];
  end;

  for I := 0 to High(Modifiers) do
  begin
    Idx := FModIndex.IndexOf(Modifiers[I].SourceTalent);
    if Idx < 0 then
    begin
      BagM := TModBag.Create;
      FModIndex.AddObject(Modifiers[I].SourceTalent, BagM);
    end
    else
      BagM := TModBag(FModIndex.Objects[Idx]);
    SetLength(BagM.Items, Length(BagM.Items) + 1);
    BagM.Items[High(BagM.Items)] := Modifiers[I];
  end;
  FSealed := True;
end;

procedure TCatalog.Ensure;
begin
  if not FSealed then
    Seal;
end;

function TCatalog.StatFr(const StatId: string): string;
var
  I: Integer;
begin
  Ensure;
  I := FStatIndex.IndexOf(StatId);
  if I >= 0 then
    Exit(Stats[PtrInt(FStatIndex.Objects[I])].NameFr);
  Result := StatId;
end;

function TCatalog.Localized(const En, Fr: string): string;
begin
  if SameText(Lang, 'fr') and (Trim(Fr) <> '') then
    Result := Fr
  else if Trim(En) <> '' then
    Result := En
  else
    Result := Fr;
end;

function TCatalog.StatCaption(const StatId: string): string;
var
  I: Integer;
  S: TStatInfo;
begin
  Ensure;
  I := FStatIndex.IndexOf(StatId);
  if I < 0 then
    Exit(StatId);
  S := Stats[PtrInt(FStatIndex.Objects[I])];
  Result := Localized(S.NameEn, S.NameFr);
  if Result = '' then
    Result := StatId;
end;

function TCatalog.TalentCaption(const EnglishName: string): string;
var
  Info: TTalentInfo;
begin
  if EnglishName = '' then
    Exit('');
  Info := TalentByName(EnglishName);
  if Info.Name = '' then
    Exit(EnglishName);
  Result := Localized(Info.Name, Info.NameFr);
end;

function TCatalog.BrandById(const Id: string): TBrand;
var
  I: Integer;
begin
  Ensure;
  Result := Default(TBrand);
  I := FBrandIndex.IndexOf(Id);
  if I >= 0 then
    Result := Brands[PtrInt(FBrandIndex.Objects[I])];
end;

function TCatalog.SetById(const Id: string): TGearSetInfo;
var
  I: Integer;
begin
  Ensure;
  Result := Default(TGearSetInfo);
  I := FSetIndex.IndexOf(Id);
  if I >= 0 then
    Result := Sets[PtrInt(FSetIndex.Objects[I])];
end;

function TCatalog.AttributeById(const Id: string): TAttributeInfo;
var
  I: Integer;
begin
  Ensure;
  Result := Default(TAttributeInfo);
  I := FAttrIndex.IndexOf(Id);
  if I >= 0 then
    Result := Attributes[PtrInt(FAttrIndex.Objects[I])];
end;

function TCatalog.GearModById(const Id: string): TGearModInfo;
var
  I: Integer;
begin
  Result := Default(TGearModInfo);
  for I := 0 to High(GearMods) do
    if GearMods[I].Id = Id then
      Exit(GearMods[I]);
end;

procedure TCatalog.ResolveRoll(var Roll: TRoll);
var
  A: TAttributeInfo;
  M: TGearModInfo;
  I: Integer;
begin
  A := AttributeById(Roll.AttributeId);
  if A.Id <> '' then
  begin
    Roll.StatId := A.StatId;
    Roll.IsPercent := A.IsPercent;
    Exit;
  end;
  M := GearModById(Roll.AttributeId);
  if M.Id <> '' then
  begin
    Roll.StatId := M.StatId;
    Roll.IsPercent := M.IsPercent;
    Exit;
  end;
  for I := 0 to High(WeaponMods) do
    if WeaponMods[I].Id = Roll.AttributeId then
    begin
      Roll.StatId := WeaponMods[I].StatId;
      Roll.IsPercent := WeaponMods[I].IsPercent;
      Exit;
    end;
  if Roll.StatId = '' then
    Roll.StatId := Roll.AttributeId;
end;

function TCatalog.FindGear(const RefId: string): Integer;
var
  I: Integer;
begin
  Ensure;
  I := FGearIndex.IndexOf(RefId);
  if I < 0 then
    Exit(-1);
  Result := PtrInt(FGearIndex.Objects[I]);
end;

function TCatalog.FindWeapon(const RefId: string): Integer;
var
  I: Integer;
begin
  Ensure;
  I := FWeaponIndex.IndexOf(RefId);
  if I < 0 then
    Exit(-1);
  Result := PtrInt(FWeaponIndex.Objects[I]);
end;

function TCatalog.BonusesOf(const OwnerKind, OwnerId: string): TBonusBag;
var
  I: Integer;
begin
  Ensure;
  I := FBonusIndex.IndexOf(OwnerKind + '|' + OwnerId);
  if I < 0 then
    Result := nil
  else
    Result := TBonusBag(FBonusIndex.Objects[I]);
end;

function TCatalog.EffectsOf(const TalentName: string): TEffectBag;
var
  I: Integer;
begin
  Ensure;
  I := FEffectIndex.IndexOf(TalentName);
  if I < 0 then
    Result := nil
  else
    Result := TEffectBag(FEffectIndex.Objects[I]);
end;

function TCatalog.ModifiersOf(const TalentName: string): TModBag;
var
  I: Integer;
begin
  Ensure;
  I := FModIndex.IndexOf(TalentName);
  if I < 0 then
    Result := nil
  else
    Result := TModBag(FModIndex.Objects[I]);
end;

function TCatalog.TalentByName(const Name: string): TTalentInfo;
var
  I: Integer;
begin
  Ensure;
  Result := Default(TTalentInfo);
  I := FTalentIndex.IndexOf(Name);
  if I >= 0 then
    Result := Talents[PtrInt(FTalentIndex.Objects[I])];
end;

function TCatalog.AttributesMatching(const CompatSlug, Exclusions: string): TAttributeArray;
var
  I, N: Integer;
begin
  Ensure;
  N := 0;
  SetLength(Result, 0);
  for I := 0 to High(Attributes) do
    if HasToken(Attributes[I].Compatibility, CompatSlug) and
       not ExclusionListed(Exclusions, Attributes[I].Id) then
    begin
      SetLength(Result, N + 1);
      Result[N] := Attributes[I];
      Inc(N);
    end;
end;

end.
