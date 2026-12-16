unit uScoring;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, uModels, uCatalog, uSynergy;

type
  TAgg = record
    Names: array of string;
    Pct: array of Double;
    Flat: array of Double;
    Amp: Double;
    Incoming: Double;
    Dr: Double;
    Util: Double;
  end;

function HeadshotRate(const WeaponClass: string): Double;
function ComputeSustain(BaseDamage, Rpm, MagSize, ReloadTime, Wd, Wtd, Dtoc, Dta, Dth,
  Amp, Chc, Chd, Hsd, HsRate: Double): Double;
{ WithLines = False évite de composer le texte explicatif : la recherche de
  builds évalue des dizaines de milliers de combinaisons et ne lit que le score. }
function ScoreLoadout(const L: TLoadout; Cat: TCatalog; const Req: TBuildRequest;
  WithLines: Boolean = True): TScore;
function MeasureStat(const L: TLoadout; Cat: TCatalog; const Req: TBuildRequest;
  const StatId: string; out Pct, Flat: Double): Boolean;
function TalentIsActive(const Sc: TScore; const Name: string): Boolean;
function TalentObjectivePower(Cat: TCatalog; const TalentName: string; const Req: TBuildRequest): Double;
function StatPreference(const Req: TBuildRequest; const StatId: string): Double;
procedure ApplyObjectivePreset(var Req: TBuildRequest);
function PieceCount(const L: TLoadout; const GroupId: string; IsSet: Boolean): Integer;
function NinjaActive(const L: TLoadout): Boolean;

implementation

procedure AggInit(out A: TAgg);
begin
  A := Default(TAgg);
  A.Amp := 1;
  A.Incoming := 1;
end;

procedure AggUnique(var A: TAgg);
begin
  SetLength(A.Names, Length(A.Names));
  SetLength(A.Pct, Length(A.Pct));
  SetLength(A.Flat, Length(A.Flat));
end;

function AggIndex(var A: TAgg; const Stat: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(A.Names) do
    if A.Names[I] = Stat then
      Exit(I);
  I := Length(A.Names);
  SetLength(A.Names, I + 1);
  SetLength(A.Pct, I + 1);
  SetLength(A.Flat, I + 1);
  A.Names[I] := Stat;
  Result := I;
end;

procedure AggAddPct(var A: TAgg; const Stat: string; Amount: Double);
var
  I: Integer;
begin
  if Amount = 0 then
    Exit;
  I := AggIndex(A, Stat);
  A.Pct[I] := A.Pct[I] + Amount;
end;

procedure AggAddFlat(var A: TAgg; const Stat: string; Amount: Double);
var
  I: Integer;
begin
  if Amount = 0 then
    Exit;
  I := AggIndex(A, Stat);
  A.Flat[I] := A.Flat[I] + Amount;
end;

function AggPct(const A: TAgg; const Stat: string): Double;
var
  I: Integer;
begin
  for I := 0 to High(A.Names) do
    if A.Names[I] = Stat then
      Exit(A.Pct[I]);
  Result := 0;
end;

function AggFlat(const A: TAgg; const Stat: string): Double;
var
  I: Integer;
begin
  for I := 0 to High(A.Names) do
    if A.Names[I] = Stat then
      Exit(A.Flat[I]);
  Result := 0;
end;

function HeadshotRate(const WeaponClass: string): Double;
begin
  if WeaponClass = 'assault-rifle' then Exit(0.35);
  if WeaponClass = 'rifle' then Exit(0.55);
  if WeaponClass = 'marksman-rifle' then Exit(0.80);
  if WeaponClass = 'smg' then Exit(0.22);
  if WeaponClass = 'lmg' then Exit(0.28);
  if WeaponClass = 'shotgun' then Exit(0.18);
  if WeaponClass = 'pistol' then Exit(0.30);
  Result := 0.30;
end;

function ComputeSustain(BaseDamage, Rpm, MagSize, ReloadTime, Wd, Wtd, Dtoc, Dta, Dth,
  Amp, Chc, Chd, Hsd, HsRate: Double): Double;
var
  PerBullet, Cycle, FireTime: Double;
begin
  if (BaseDamage <= 0) or (Rpm <= 1) or (MagSize <= 0) then
    Exit(0);
  if Chc < 0 then
    Chc := 0;
  if Chc > 0.60 then
    Chc := 0.60;
  if ReloadTime < 0.05 then
    ReloadTime := 0.05;
  if Amp < 0.01 then
    Amp := 0.01;
  PerBullet := BaseDamage * (1 + Wd) * (1 + Wtd) * (1 + Dtoc) * (1 + Dta) * (1 + Dth) *
    Amp * (1 + Chc * Chd) * (1 + Hsd * HsRate);
  FireTime := MagSize / Rpm * 60;
  Cycle := FireTime + ReloadTime;
  if Cycle <= 0 then
    Exit(0);
  Result := PerBullet * MagSize / Cycle;
end;

procedure ApplyObjectivePreset(var Req: TBuildRequest);
begin
  if Req.Objective = 'tank' then
  begin
    Req.WDps := 0.08;
    Req.WTank := 1;
    Req.WSkill := 0.08;
    Req.WUtil := 0.25;
  end
  else if Req.Objective = 'skill' then
  begin
    Req.WDps := 0.08;
    Req.WTank := 0.08;
    Req.WSkill := 1;
    Req.WUtil := 0.3;
  end
  else if Req.Objective = 'hybrid' then
  begin
    Req.WDps := 0.40;
    Req.WTank := 0.30;
    Req.WSkill := 0.30;
    Req.WUtil := 0.15;
  end
  else if Req.Objective = 'custom' then
  begin
    if Req.WDps + Req.WTank + Req.WSkill + Req.WUtil <= 0 then
    begin
      Req.WDps := 1;
      Req.WTank := 1;
      Req.WSkill := 1;
      Req.WUtil := 0.2;
    end;
  end
  else
  begin
    Req.Objective := 'dps';
    Req.WDps := 1;
    Req.WTank := 0.05;
    Req.WSkill := 0.05;
    Req.WUtil := 0.05;
  end;
end;

function StatPreference(const Req: TBuildRequest; const StatId: string): Double;
var
  DpsW, TankW, SkillW: Double;
begin
  DpsW := 0;
  TankW := 0;
  SkillW := 0;
  if (StatId = 'weapon-damage') or (StatId = 'assault-rifle-damage') or
     (StatId = 'lmg-damage') or (StatId = 'smg-damage') or (StatId = 'rifle-damage') or
     (StatId = 'marksman-rifle-damage') or (StatId = 'shotgun-damage') or
     (StatId = 'pistol-damage') then
    DpsW := 10
  else if StatId = 'critical-hit-chance' then
    DpsW := 8
  else if StatId = 'critical-hit-damage' then
    DpsW := 9
  else if StatId = 'headshot-damage' then
    DpsW := 7
  else if (StatId = 'dtoc') or (StatId = 'damage-to-armor') then
    DpsW := 6
  else if StatId = 'health-damage' then
    DpsW := 4
  else if (StatId = 'rate-of-fire') or (StatId = 'magazine-size') then
    DpsW := 3
  else if (StatId = 'weapon-handling') or (StatId = 'reload-speed') then
    DpsW := 2;

  if StatId = 'armor' then
    TankW := 12
  else if (StatId = 'armor-regeneration') or (StatId = 'total-armor') or (StatId = 'bonus-armor') then
    TankW := 8
  else if (StatId = 'hazard-protection') or (StatId = 'damage-resistance') then
    TankW := 6
  else if (StatId = 'incoming-repairs') or (StatId = 'protection-from-elites') or
          (StatId = 'explosive-resistance') or (StatId = 'armor-on-kill') then
    TankW := 4;

  if StatId = 'skill-tier' then
    SkillW := 14
  else if (StatId = 'skill-damage') or (StatId = 'skill-efficiency') then
    SkillW := 8
  else if (StatId = 'skill-haste') or (StatId = 'status-effects') or (StatId = 'repair-skills') then
    SkillW := 6
  else if (StatId = 'skill-duration') or (StatId = 'explosive-damage') or (StatId = 'skill-health') then
    SkillW := 4;

  Result := DpsW * Req.WDps + TankW * Req.WTank + SkillW * Req.WSkill;
end;

function TalentObjectivePower(Cat: TCatalog; const TalentName: string; const Req: TBuildRequest): Double;
var
  Bag: TEffectBag;
  E: TTalentEffect;
  I: Integer;
  Weight: Double;
begin
  Result := 0;
  if TalentName = '' then
    Exit;
  Bag := Cat.EffectsOf(TalentName);
  if Bag = nil then
    Exit;
  for I := 0 to High(Bag.Items) do
  begin
    E := Bag.Items[I];
    if E.Bucket = 'incoming' then
      Weight := -4 * Req.WTank
    else if E.Bucket = 'utility' then
      Weight := 0.15 * Req.WUtil
    else if E.Bucket = 'dr' then
      Weight := 0.4 * Req.WTank
    else if E.Bucket = 'amp' then
      Weight := 0.35 * Req.WDps
    else
      Weight := StatPreference(Req, E.StatId) * 0.05;
    Result := Result + E.Amount * E.Uptime * Weight;
  end;
  if SameText(TalentName, 'Core Exercise') then
    Result := Result + 25 * (Req.WDps + Req.WTank + Req.WSkill);
  if SameText(TalentName, 'Resourceful') then
    Result := Result + 18 * Max(Req.WDps, Max(Req.WTank, Req.WSkill));
end;

function NinjaActive(const L: TLoadout): Boolean;
begin
  Result := L.Filled[GS_BACKPACK] and SameText(L.Slots[GS_BACKPACK].Talent, 'Resourceful');
end;

function PieceCount(const L: TLoadout; const GroupId: string; IsSet: Boolean): Integer;
var
  I: Integer;
  Id: string;
begin
  Result := 0;
  if GroupId = '' then
    Exit;
  for I := 0 to 5 do
    if L.Filled[I] then
    begin
      if IsSet then
        Id := L.Slots[I].SetId
      else
        Id := L.Slots[I].BrandId;
      if Id = GroupId then
        Inc(Result);
    end;
  if NinjaActive(L) and (Result > 0) then
    Inc(Result);
end;

procedure AddLine(var Sc: TScore; const Text: string);
begin
  SetLength(Sc.Lines, Length(Sc.Lines) + 1);
  Sc.Lines[High(Sc.Lines)] := Text;
end;

procedure AddTalent(List: TStringList; const Name: string);
begin
  if (Name <> '') and (List.IndexOf(Name) < 0) then
    List.Add(Name);
end;

function ListHas(List: TStringList; const Name: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to List.Count - 1 do
    if SameText(List[I], Name) then
      Exit(True);
  Result := False;
end;

procedure ApplyTalent(var A: TAgg; Cat: TCatalog; const TalentName: string;
  Active: TStringList; InGroup: Boolean; Factor: Double);
var
  Bag: TEffectBag;
  Mods: TModBag;
  E: TTalentEffect;
  ScaleA, ScaleU, Uptime, Value: Double;
  I, J, K: Integer;
begin
  if TalentName = '' then
    Exit;
  Bag := Cat.EffectsOf(TalentName);
  if Bag = nil then
    Exit;
  for I := 0 to High(Bag.Items) do
  begin
    E := Bag.Items[I];
    ScaleA := 1;
    ScaleU := 1;
    for J := 0 to Active.Count - 1 do
    begin
      Mods := Cat.ModifiersOf(Active[J]);
      if Mods = nil then
        Continue;
      for K := 0 to High(Mods.Items) do
        if SameText(Mods.Items[K].TargetEffectId, E.EffectId) then
        begin
          ScaleA := ScaleA * Mods.Items[K].ScaleAmount;
          ScaleU := ScaleU * Mods.Items[K].ScaleUptime;
        end;
    end;
    Uptime := E.Uptime * ScaleU * Factor;
    if Uptime > 1 then
      Uptime := 1;
    if Uptime < 0 then
      Uptime := 0;
    if E.RequiresAlly and not InGroup then
      Uptime := Uptime * 0.2;
    Value := E.Amount * Uptime * ScaleA;
    if E.Bucket = 'amp' then
      A.Amp := A.Amp * (1 + Value / 100)
    else if E.Bucket = 'incoming' then
      A.Incoming := A.Incoming * (1 + Value / 100)
    else if E.Bucket = 'dr' then
      A.Dr := A.Dr + Value / 100
    else if E.Bucket = 'utility' then
      A.Util := A.Util + Value
    else if E.Bucket = 'flat' then
      AggAddFlat(A, E.StatId, Value)
    else
      AggAddPct(A, E.StatId, Value);
  end;
end;

procedure AddRolls(var A: TAgg; const It: TItem);
var
  I: Integer;
begin
  for I := 0 to High(It.Rolls) do
    if It.Rolls[I].IsPercent then
      AggAddPct(A, It.Rolls[I].StatId, It.Rolls[I].Value)
    else
      AggAddFlat(A, It.Rolls[I].StatId, It.Rolls[I].Value);
end;

procedure AddBestWeaponMods(var A: TAgg; const It: TItem; Cat: TCatalog; const Req: TBuildRequest);
var
  S, M, Best: Integer;
  Mode, Ident, Excl: string;
  HasValue, Pct: Boolean;
  Value: Double;
  Covered: Boolean;
  BestWeight, W: Double;
  Key: string;
  Cached: Integer;
begin
  if not Req.UseBestWeaponMods then
    Exit;
  for S := 0 to High(It.Specs) do
  begin
    if (It.Specs[S].Kind <> 'optics') and (It.Specs[S].Kind <> 'magazine') and
       (It.Specs[S].Kind <> 'muzzle') and (It.Specs[S].Kind <> 'underbarrel') then
      Continue;
    Covered := False;
    for M := 0 to High(It.Rolls) do
      if It.Rolls[M].SlotKind = It.Specs[S].Kind then
        Covered := True;
    if Covered then
      Continue;
    ParseSlotSpec(It.Specs[S].Spec, Mode, Ident, HasValue, Value, Pct, Excl);
    if Mode <> 'type' then
      Continue;
    Key := Ident + '#' + IntToStr(Round(Req.WDps * 1000)) + ',' +
      IntToStr(Round(Req.WTank * 1000)) + ',' + IntToStr(Round(Req.WSkill * 1000));
    Cached := Cat.ModChoices.IndexOf(Key);
    if Cached >= 0 then
      Best := PtrInt(Cat.ModChoices.Objects[Cached])
    else
    begin
      Best := -1;
      BestWeight := 0;
      for M := 0 to High(Cat.WeaponMods) do
        if (Cat.WeaponMods[M].StatId <> '') and HasToken(Cat.WeaponMods[M].Compatibility, Ident) then
        begin
          W := StatPreference(Req, Cat.WeaponMods[M].StatId) * Cat.WeaponMods[M].Amount;
          if W > BestWeight then
          begin
            BestWeight := W;
            Best := M;
          end;
        end;
      Cat.ModChoices.AddObject(Key, TObject(PtrInt(Best)));
    end;
    if Best >= 0 then
    begin
      if Cat.WeaponMods[Best].IsPercent then
        AggAddPct(A, Cat.WeaponMods[Best].StatId, Cat.WeaponMods[Best].Amount)
      else
        AggAddFlat(A, Cat.WeaponMods[Best].StatId, Cat.WeaponMods[Best].Amount);
    end;
  end;
end;

function WeaponBurstAndSustain(const W: TItem; const Base: TAgg; Cat: TCatalog;
  const Req: TBuildRequest; const Ctx: TSynergyContext; out Burst: Double): Double;
var
  A: TAgg;
  Chc, Chd, Hsd, HsRate: Double;
  PerBullet, Rpm: Double;
  OneTalent: TStringList;
begin
  A := Base;
  AggUnique(A);
  AddRolls(A, W);
  AddBestWeaponMods(A, W, Cat, Req);
  if W.Talent <> '' then
  begin
    OneTalent := TStringList.Create;
    try
      OneTalent.Add(W.Talent);
      ApplyTalent(A, Cat, W.Talent, OneTalent, Req.InGroup, SynergyFactor(W.Talent, Ctx));
    finally
      OneTalent.Free;
    end;
  end;
  Chc := AggPct(A, 'critical-hit-chance');
  if Chc > 60 then
    Chc := 60;
  if Chc < 0 then
    Chc := 0;
  Chd := (25 + AggPct(A, 'critical-hit-damage')) / 100;
  HsRate := HeadshotRate(W.WeaponClass);
  if Req.HeadshotCapPct > 0 then
    HsRate := Min(HsRate, Req.HeadshotCapPct / 100);
  Hsd := (W.BaseHsd + AggPct(A, 'headshot-damage')) / 100;
  if (W.BaseDamage <= 0) or (W.Rpm <= 1) or (W.Mag <= 0) then
  begin
    Burst := 0;
    Exit(0);
  end;
  { Tir chargé (Nemesis) : la charge allonge l'intervalle entre deux tirs. }
  Rpm := W.Rpm;
  if ChargeTime(W.Talent) > 0 then
    Rpm := 60 / (60 / Rpm + ChargeTime(W.Talent));
  PerBullet := W.BaseDamage *
    (1 + AggPct(A, 'weapon-damage') / 100) *
    (1 + AggPct(A, ClassDamageStat(W.WeaponClass)) / 100) *
    (1 + AggPct(A, 'dtoc') / 100) *
    (1 + AggPct(A, 'damage-to-armor') / 100) *
    (1 + AggPct(A, 'health-damage') / 100) *
    A.Amp *
    (1 + (Chc / 100) * Chd) *
    (1 + Hsd * HsRate);
  Burst := PerBullet * Rpm / 60;
  Result := ComputeSustain(
    W.BaseDamage,
    Rpm * (1 + AggPct(A, 'rate-of-fire') / 100),
    W.Mag * (1 + AggPct(A, 'magazine-size') / 100),
    W.ReloadTime / (1 + AggPct(A, 'reload-speed') / 100),
    AggPct(A, 'weapon-damage') / 100,
    AggPct(A, ClassDamageStat(W.WeaponClass)) / 100,
    AggPct(A, 'dtoc') / 100,
    AggPct(A, 'damage-to-armor') / 100,
    AggPct(A, 'health-damage') / 100,
    A.Amp,
    Chc / 100,
    Chd,
    Hsd,
    HsRate);
end;

procedure CountCores(const L: TLoadout; out RedN, BlueN, YellowN: Integer;
  out RedSum, BlueSum: Double);
var
  I, R: Integer;
begin
  RedN := 0;
  BlueN := 0;
  YellowN := 0;
  RedSum := 0;
  BlueSum := 0;
  for I := 0 to 5 do
    if L.Filled[I] then
      for R := 0 to High(L.Slots[I].Rolls) do
        if L.Slots[I].Rolls[R].SlotKind = 'core' then
        begin
          if L.Slots[I].Rolls[R].StatId = 'weapon-damage' then
          begin
            Inc(RedN);
            RedSum := RedSum + L.Slots[I].Rolls[R].Value;
          end
          else if L.Slots[I].Rolls[R].StatId = 'armor' then
          begin
            Inc(BlueN);
            BlueSum := BlueSum + L.Slots[I].Rolls[R].Value;
          end
          else if L.Slots[I].Rolls[R].StatId = 'skill-tier' then
            Inc(YellowN);
        end;
end;

function NameIsClassDamage(const Stat: string): Boolean;
begin
  Result := (Stat = 'assault-rifle-damage') or (Stat = 'lmg-damage') or
    (Stat = 'smg-damage') or (Stat = 'rifle-damage') or
    (Stat = 'marksman-rifle-damage') or (Stat = 'shotgun-damage');
end;

function ScoreLoadout(const L: TLoadout; Cat: TCatalog; const Req: TBuildRequest;
  WithLines: Boolean): TScore;
var
  A: TAgg;
  I, P: Integer;
  Active: TStringList;
  Bag: TBonusBag;
  B: TBonus;
  Info: TGearSetInfo;
  Brand: TBrand;
  Count: Integer;
  RedN, BlueN, YellowN: Integer;
  RedSum, BlueSum, Share, WdOne, ArmOne: Double;
  SeenBrand, SeenSet: TStringList;
  Tier: Double;
  Weapon: TItem;
  HasWeapon: Boolean;
  Burst: Double;
  RegenFlat, Hazard, EffArmor: Double;
  Ctx: TSynergyContext;
  Note: string;
  S: Integer;
begin
  Result := Default(TScore);
  if Cat = nil then
    Exit;
  AggInit(A);
  SeenBrand := TStringList.Create;
  SeenSet := TStringList.Create;
  Active := TStringList.Create;
  try
    SeenBrand.Sorted := True;
    SeenSet.Sorted := True;
    SeenBrand.Duplicates := dupIgnore;
    SeenSet.Duplicates := dupIgnore;

    for I := 0 to 5 do
      if L.Filled[I] then
      begin
        AddRolls(A, L.Slots[I]);
        if L.Slots[I].Talent <> '' then
          AddTalent(Active, L.Slots[I].Talent);
        if L.Slots[I].BrandId <> '' then
          SeenBrand.Add(L.Slots[I].BrandId);
        if L.Slots[I].SetId <> '' then
          SeenSet.Add(L.Slots[I].SetId);
      end;

    for I := 0 to SeenBrand.Count - 1 do
    begin
      Count := PieceCount(L, SeenBrand[I], False);
      Bag := Cat.BonusesOf('brand', SeenBrand[I]);
      Brand := Cat.BrandById(SeenBrand[I]);
      if Bag <> nil then
        for P := 0 to High(Bag.Items) do
        begin
          B := Bag.Items[P];
          if Count >= B.Pieces then
          begin
            if B.StatId <> '' then
            begin
              if B.IsPercent then
                AggAddPct(A, B.StatId, B.Amount)
              else
                AggAddFlat(A, B.StatId, B.Amount);
            end;
            if B.TalentName <> '' then
              AddTalent(Active, B.TalentName);
            if (Brand.Name <> '') and (B.StatId <> '') then
              if WithLines then AddLine(Result, Format('%d pièce(s) %s : +%s %s',
                [B.Pieces, Cat.Localized(Brand.Name, Brand.NameFr),
                 FormatFloat('0.##', B.Amount), Cat.StatCaption(B.StatId)]));
          end;
        end;
    end;

    for I := 0 to SeenSet.Count - 1 do
    begin
      Count := PieceCount(L, SeenSet[I], True);
      Info := Cat.SetById(SeenSet[I]);
      Bag := Cat.BonusesOf('gearset', SeenSet[I]);
      if Bag <> nil then
        for P := 0 to High(Bag.Items) do
        begin
          B := Bag.Items[P];
          if Count >= B.Pieces then
          begin
            if B.StatId <> '' then
            begin
              if B.IsPercent then
                AggAddPct(A, B.StatId, B.Amount)
              else
                AggAddFlat(A, B.StatId, B.Amount);
              if Info.Name <> '' then
                if WithLines then AddLine(Result, Format('%d pièce(s) %s : +%s %s',
                  [B.Pieces, Cat.Localized(Info.Name, Info.NameFr),
                   FormatFloat('0.##', B.Amount), Cat.StatCaption(B.StatId)]));
            end;
          end;
        end;
      if (Count >= 4) and (Info.Talent4 <> '') then
      begin
        AddTalent(Active, Info.Talent4);
        if WithLines then AddLine(Result, Format('4 pièces %s : %s',
          [Cat.Localized(Info.Name, Info.NameFr), Cat.TalentCaption(Info.Talent4)]));
      end;
    end;

    if NinjaActive(L) then
      if WithLines then AddLine(Result, 'NinjaBike : +1 pièce pour chaque marque et ensemble porté.');

    for I := 0 to 5 do
      if L.Filled[I] and (L.Slots[I].Talent <> '') then
        if WithLines then AddLine(Result, FrSlot(GEAR_SLOT_IDS[I]) + ' : ' +
          Cat.TalentCaption(L.Slots[I].Talent));

    CountCores(L, RedN, BlueN, YellowN, RedSum, BlueSum);
    Result.RedCores := RedN;
    Result.BlueCores := BlueN;
    Result.YellowCores := YellowN;

    if ListHas(Active, 'Core Exercise') then
    begin
      Share := 0.5;
      if ListHas(Active, 'Inner Core') then
        Share := 0.8;
      if RedN > 0 then
        WdOne := RedSum / RedN
      else
        WdOne := 15;
      if BlueN > 0 then
        ArmOne := BlueSum / BlueN
      else
        ArmOne := 170000;
      AggAddPct(A, 'weapon-damage', Share * WdOne * (BlueN + YellowN));
      AggAddFlat(A, 'armor', Share * ArmOne * (RedN + YellowN));
      AggAddPct(A, 'skill-efficiency', Share * 15 * (RedN + YellowN));
      if WithLines then AddLine(Result, Format('Core Exercise : %.0f %% des autres cœurs.', [Share * 100]));
    end;

    if Req.UseWatch then
    begin
      AggAddPct(A, 'weapon-damage', 10);
      AggAddPct(A, 'critical-hit-chance', 10);
      AggAddPct(A, 'critical-hit-damage', 20);
      AggAddPct(A, 'headshot-damage', 20);
      AggAddPct(A, 'total-armor', 10);
      AggAddPct(A, 'hazard-protection', 10);
      AggAddPct(A, 'skill-damage', 10);
      AggAddPct(A, 'skill-haste', 10);
      AggAddPct(A, 'repair-skills', 10);
      AggAddPct(A, 'status-effects', 10);
    end;

    if Req.Specialization <> '' then
      for P := 0 to High(Cat.SpecPassives) do
        if SameText(Cat.SpecPassives[P].SpecId, Req.Specialization) then
        begin
          if Cat.SpecPassives[P].IsPercent then
            AggAddPct(A, Cat.SpecPassives[P].StatId, Cat.SpecPassives[P].Amount)
          else
            AggAddFlat(A, Cat.SpecPassives[P].StatId, Cat.SpecPassives[P].Amount);
          if WithLines then AddLine(Result, 'Spécialisation ' + Req.Specialization + ' : +' +
            FormatFloat('0.##', Cat.SpecPassives[P].Amount) + ' ' +
            Cat.StatCaption(Cat.SpecPassives[P].StatId));
        end;

    HasWeapon := False;
    Weapon := EmptyItem;
    if L.HasPrimary and (L.Primary.Kind = 'weapon') then
    begin
      Weapon := L.Primary;
      HasWeapon := True;
    end
    else if L.HasSecondary and (L.Secondary.Kind = 'weapon') then
    begin
      Weapon := L.Secondary;
      HasWeapon := True;
    end;
    { Contexte de synergie : ce que le reste du build apporte aux talents. }
    Ctx := Default(TSynergyContext);
    Ctx.Enabled := not Req.NoSynergy;
    if HasWeapon then
      Ctx.WeaponClass := Weapon.WeaponClass;
    if L.HasPrimary and L.HasSecondary then
      Ctx.SecondClass := L.Secondary.WeaponClass;
    Ctx.CritChance := AggPct(A, 'critical-hit-chance');
    if HasWeapon then
      for I := 0 to High(Weapon.Rolls) do
        if Weapon.Rolls[I].StatId = 'critical-hit-chance' then
          Ctx.CritChance := Ctx.CritChance + Weapon.Rolls[I].Value;
    Ctx.SkillTier := AggFlat(A, 'skill-tier');
    for I := 0 to Active.Count - 1 do
      Ctx.Sources := Ctx.Sources + TalentSources(Active[I]);
    if HasWeapon then
      Ctx.Sources := Ctx.Sources + TalentSources(Weapon.Talent);

    { Contexte gardé dans le score : la fiche du build explique chaque talent. }
    Result.SynEnabled := Ctx.Enabled;
    Result.SynCritChance := Ctx.CritChance;
    Result.SynSkillTier := Ctx.SkillTier;
    Result.SynSources := 0;
    if ssStatus in Ctx.Sources then
      Result.SynSources := Result.SynSources or 1;
    if ssPulse in Ctx.Sources then
      Result.SynSources := Result.SynSources or 2;
    if ssBonusArmor in Ctx.Sources then
      Result.SynSources := Result.SynSources or 4;
    for I := 0 to Active.Count - 1 do
      ApplyTalent(A, Cat, Active[I], Active, Req.InGroup, SynergyFactor(Active[I], Ctx));

    Tier := AggFlat(A, 'skill-tier');
    if Tier > 6 then
      Tier := 6;
    if Tier < 0 then
      Tier := 0;
    Result.SkillTier := Tier;
    Result.WeaponDamage := AggPct(A, 'weapon-damage');
    Result.CritChance := AggPct(A, 'critical-hit-chance');
    if Result.CritChance > 60 then
      Result.CritChance := 60;
    Result.CritDamage := 25 + AggPct(A, 'critical-hit-damage');
    Result.Headshot := AggPct(A, 'headshot-damage');
    Result.AmpFactor := A.Amp;
    EffArmor := AggFlat(A, 'armor') * (1 + AggPct(A, 'total-armor') / 100);
    EffArmor := EffArmor * (1 + AggPct(A, 'bonus-armor') / 200);
    RegenFlat := AggFlat(A, 'armor-regeneration');
    EffArmor := EffArmor * (1 + AggPct(A, 'armor-regeneration') / 100) + RegenFlat * 8;
    if A.Dr > 0.75 then
      A.Dr := 0.75;
    if A.Incoming < 0.2 then
      A.Incoming := 0.2;
    Hazard := AggPct(A, 'hazard-protection');
    if Hazard > 100 then
      Hazard := 100;
    if Hazard < 0 then
      Hazard := 0;
    Result.Armor := AggFlat(A, 'armor') * (1 + AggPct(A, 'total-armor') / 100);
    Result.TankPart := (EffArmor * (1 + A.Dr) / A.Incoming * (1 + Hazard / 200)) / 25000;
    Result.SkillPart := (1 + Tier) *
      (1 + AggPct(A, 'skill-damage') / 100) *
      (1 + AggPct(A, 'skill-haste') / 100) *
      (1 + AggPct(A, 'repair-skills') / 100) *
      (1 + AggPct(A, 'status-effects') / 100) *
      (1 + AggPct(A, 'skill-efficiency') / 100) *
      (1 + AggPct(A, 'explosive-damage') / 200) * 6;
    Result.UtilPart := A.Util;

    if HasWeapon then
    begin
      Result.SustainDps := WeaponBurstAndSustain(Weapon, A, Cat, Req, Ctx, Burst);
      Result.BurstDps := Burst;
    end;
    if HasWeapon and WithLines then
    begin
      if Weapon.Talent <> '' then
        AddLine(Result, 'Arme : ' + Cat.Localized(Weapon.Name, Weapon.NameFr) +
          ' (' + Cat.TalentCaption(Weapon.Talent) + ')')
      else
        AddLine(Result, 'Arme : ' + Cat.Localized(Weapon.Name, Weapon.NameFr));
    end;
    Result.DpsPart := Result.SustainDps / 100000;
    Result.Total := Req.WDps * Result.DpsPart + Req.WTank * Result.TankPart +
      Req.WSkill * Result.SkillPart + Req.WUtil * Result.UtilPart;

    if WithLines and Ctx.Enabled then
    begin
      for I := 0 to Active.Count - 1 do
      begin
        Note := SynergyNote(Active[I], Cat.TalentCaption(Active[I]), Ctx);
        if Note <> '' then
          AddLine(Result, 'Synergie — ' + Note);
      end;
      if HasWeapon then
      begin
        Note := SynergyNote(Weapon.Talent, Cat.TalentCaption(Weapon.Talent), Ctx);
        if Note <> '' then
          AddLine(Result, 'Synergie — ' + Note);
      end;
      if Ctx.CritChance > 60.05 then
        AddLine(Result, Format('Attention : %.1f %% de chance de critique au-delà du plafond de 60 %% sont perdus.',
          [Ctx.CritChance - 60]));
      { Un bonus de classe ne sert qu'à l'arme correspondante. }
      for S := 0 to High(A.Names) do
        if (A.Pct[S] > 0) and (Pos('-damage', A.Names[S]) > 0) and
           NameIsClassDamage(A.Names[S]) and
           (A.Names[S] <> ClassDamageStat(Ctx.WeaponClass)) and
           (A.Names[S] <> ClassDamageStat(Ctx.SecondClass)) then
          AddLine(Result, Format('Attention : +%.1f %% de %s inutilisés avec vos armes principales.',
            [A.Pct[S], Cat.StatCaption(A.Names[S])]));
    end;

    SetLength(Result.ActiveTalents, Active.Count);
    for I := 0 to Active.Count - 1 do
      Result.ActiveTalents[I] := Active[I];

    if WithLines then AddLine(Result, Format('Cœurs : %d rouge, %d bleu, %d jaune. Palier de compétence %.1f.',
      [RedN, BlueN, YellowN, Tier]));
    if WithLines then AddLine(Result, Format('Dégâts d''arme %.1f %%. Critique %.1f %% / %.1f %%. Armure %.0f.',
      [Result.WeaponDamage, Result.CritChance, Result.CritDamage, Result.Armor]));
    if WithLines then AddLine(Result, Format('DPS soutenu %.0f. Score %.2f (DPS %.1f, tank %.1f, skill %.1f, utilité %.1f).',
      [Result.SustainDps, Result.Total, Result.DpsPart, Result.TankPart, Result.SkillPart, Result.UtilPart]));
  finally
    SeenBrand.Free;
    SeenSet.Free;
    Active.Free;
  end;
end;

function TalentIsActive(const Sc: TScore; const Name: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Sc.ActiveTalents) do
    if SameText(Sc.ActiveTalents[I], Name) then
      Exit(True);
  Result := False;
end;

function MeasureStat(const L: TLoadout; Cat: TCatalog; const Req: TBuildRequest;
  const StatId: string; out Pct, Flat: Double): Boolean;
var
  Sc: TScore;
begin
  { Recompute through the public score for the handful of stats it exposes.
    Callers that need an arbitrary stat use Score fields when possible. }
  Sc := ScoreLoadout(L, Cat, Req);
  Pct := 0;
  Flat := 0;
  Result := True;
  if StatId = 'weapon-damage' then
    Pct := Sc.WeaponDamage
  else if StatId = 'critical-hit-chance' then
    Pct := Sc.CritChance
  else if StatId = 'critical-hit-damage' then
    Pct := Sc.CritDamage - 25
  else if StatId = 'headshot-damage' then
    Pct := Sc.Headshot
  else if StatId = 'armor' then
    Flat := Sc.Armor
  else if StatId = 'skill-tier' then
    Flat := Sc.SkillTier
  else
    Result := False;
end;

end.
