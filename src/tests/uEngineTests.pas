unit uEngineTests;

{$mode objfpc}{$H+}

interface

uses
  fpcunit, testregistry, uModels, uCatalog, uScoring, uOptimizer, uAnalysis, uSqlScript,
  uExchange, uConstraints, uTargetPool, uProfile, uSynergy;

type
  TEngineTests = class(TTestCase)
  published
    procedure SustainMultipliesWeaponTypeDamage;
    procedure CritChanceIsCapped;
    procedure BrandBonusNeedsThreePieces;
    procedure SetTalentRequiresFourPieces;
    procedure NinjaBikeCompletesSet;
    procedure CoreExerciseGrantsArmorToRedBuild;
    procedure SkillTierIsCapped;
    procedure GlassCannonLowersTankScore;
    procedure OptimizerPrefersStriker;
    procedure OptimizerKeepsLockedPiece;
    procedure OptimizerRequiresSet;
    procedure OptimizerAllowsOnlyOneExotic;
    procedure DominanceDetectsWorseCopy;
    procedure RecalSuggestsHigherWeightStat;
    procedure SqlSplitterRespectsQuotes;
    procedure NumbersAcceptDotAndComma;
    procedure GearModRollCountsItsStat;
    procedure JsonRoundTripKeepsDecimals;
    procedure CsvRoundTripKeepsDecimals;
    procedure OptimizerFindsRequiredExoticGear;
    procedure SidearmIsChosenByScore;
    procedure RifleTalentsNeedARifle;
    procedure NeverMoreThanTwoExotics;
    procedure ForbiddenExoticsAreAbsent;
    procedure ExcludedAndLockedPiecesAreHonoured;
    procedure WeaponClassIsHonoured;
    procedure StatMinimumIsHonoured;
    procedure TwoLockedExoticsAreExplained;
    procedure AlternativesListOtherPieces;
    procedure SetPieceCountIsHonoured;
    procedure ProfileRoundTrips;
    procedure GearAffinityFollowsBrandBonus;
    procedure WeaponFollowsClassBrand;
    procedure ResultsSpanWeaponClasses;
    procedure ChargedShotSlowsFireRate;
  end;

implementation

uses
  SysUtils, Classes;

function Gear(const Name, Slot, Brand, SetId, Talent: string; Uid: Integer; Exotic: Boolean): TItem;
begin
  Result := EmptyItem;
  Result.Uid := Uid;
  Result.RefId := Name;
  Result.Name := Name;
  Result.Kind := 'gear';
  Result.Slot := Slot;
  Result.BrandId := Brand;
  Result.SetId := SetId;
  Result.Talent := Talent;
  Result.IsExotic := Exotic;
  Result.Quantity := 1;
end;

procedure AddRoll(var It: TItem; const Kind, Stat: string; Index: Integer; Value: Double; IsPercent: Boolean);
var
  N: Integer;
begin
  N := Length(It.Rolls);
  SetLength(It.Rolls, N + 1);
  It.Rolls[N].SlotKind := Kind;
  It.Rolls[N].SlotIndex := Index;
  It.Rolls[N].AttributeId := Stat;
  It.Rolls[N].StatId := Stat;
  It.Rolls[N].Value := Value;
  It.Rolls[N].IsPercent := IsPercent;
end;

procedure AddSpec(var It: TItem; const Kind, Spec: string; Index: Integer);
var
  N: Integer;
begin
  N := Length(It.Specs);
  SetLength(It.Specs, N + 1);
  It.Specs[N].Kind := Kind;
  It.Specs[N].Index := Index;
  It.Specs[N].Spec := Spec;
end;

function Weapon(const Name, Cls: string; Uid: Integer; Damage, Rpm, Mag, Reload, Hsd: Double): TItem;
begin
  Result := EmptyItem;
  Result.Uid := Uid;
  Result.RefId := Name;
  Result.Name := Name;
  Result.Kind := 'weapon';
  Result.WeaponClass := Cls;
  Result.SlotType := 'main';
  Result.BaseDamage := Damage;
  Result.Rpm := Rpm;
  Result.Mag := Mag;
  Result.ReloadTime := Reload;
  Result.BaseHsd := Hsd;
  Result.Quantity := 1;
end;

function TinyCatalog: TCatalog;
var
  B: TBrand;
  S: TGearSetInfo;
  Bonus: TBonus;
  E: TTalentEffect;
  St: TStatInfo;
begin
  Result := TCatalog.Create;
  St.Id := 'weapon-damage';
  St.NameFr := 'Dégâts d''arme';
  Result.AddStat(St);
  St.Id := 'critical-hit-chance';
  St.NameFr := 'Chance de coup critique';
  Result.AddStat(St);
  St.Id := 'critical-hit-damage';
  St.NameFr := 'Dégâts critiques';
  Result.AddStat(St);
  St.Id := 'assault-rifle-damage';
  St.NameFr := 'Dégâts de fusil d''assaut';
  Result.AddStat(St);
  St.Id := 'armor';
  St.NameFr := 'Armure';
  Result.AddStat(St);
  St.Id := 'skill-tier';
  St.NameFr := 'Palier de compétence';
  Result.AddStat(St);
  St.Id := 'headshot-damage';
  St.NameFr := 'Dégâts de tête';
  Result.AddStat(St);

  B.Id := 'brand:grupo';
  B.Name := 'Grupo';
  B.DefaultCore := 'weapon-damage';
  Result.AddBrand(B);
  Bonus := Default(TBonus);
  Bonus.OwnerKind := 'brand';
  Bonus.OwnerId := 'brand:grupo';
  Bonus.Pieces := 1;
  Bonus.StatId := 'critical-hit-damage';
  Bonus.Amount := 15;
  Bonus.IsPercent := True;
  Result.AddBonus(Bonus);

  B.Id := 'brand:fenris';
  B.Name := 'Fenris';
  B.DefaultCore := 'weapon-damage';
  Result.AddBrand(B);
  Bonus.OwnerId := 'brand:fenris';
  Bonus.Pieces := 3;
  Bonus.StatId := 'assault-rifle-damage';
  Bonus.Amount := 10;
  Result.AddBonus(Bonus);

  S.Id := 'set:striker';
  S.Name := 'Striker';
  S.DefaultCore := 'weapon-damage';
  S.Talent4 := 'Striker''s Gamble';
  Result.AddSet(S);
  E.TalentName := 'Striker''s Gamble';
  E.EffectId := 'striker-amp';
  E.Bucket := 'amp';
  E.StatId := 'damage-amp';
  E.Amount := 65;
  E.Uptime := 1;
  E.RequiresAlly := False;
  Result.AddEffect(E);

  E.TalentName := 'Glass Cannon';
  E.EffectId := 'gc-amp';
  E.Bucket := 'amp';
  E.StatId := 'damage-amp';
  E.Amount := 25;
  E.Uptime := 1;
  Result.AddEffect(E);
  E.EffectId := 'gc-in';
  E.Bucket := 'incoming';
  E.StatId := 'incoming-damage';
  E.Amount := 50;
  Result.AddEffect(E);

  E.TalentName := 'Core Exercise';
  E.EffectId := 'none';
  E.Bucket := 'utility';
  E.StatId := 'utility';
  E.Amount := 0;
  Result.AddEffect(E);

  Result.Seal;
end;

procedure TEngineTests.SustainMultipliesWeaponTypeDamage;
var
  Plain, Typed: Double;
begin
  Plain := ComputeSustain(1000, 60, 30, 1, 1.0, 0, 0, 0, 0, 1, 0, 0.25, 0, 0);
  Typed := ComputeSustain(1000, 60, 30, 1, 1.0, 1.0, 0, 0, 0, 1, 0, 0.25, 0, 0);
  AssertTrue('Le bonus de type d''arme multiplie les dégâts d''arme', Typed > Plain * 1.9);
  AssertTrue(Typed < Plain * 2.1);
end;

procedure TEngineTests.CritChanceIsCapped;
var
  Cat: TCatalog;
  L: TLoadout;
  It: TItem;
  Req: TBuildRequest;
  Sc: TScore;
  I: Integer;
begin
  Cat := TinyCatalog;
  try
    L := EmptyLoadout;
    Req := DefaultRequest;
    Req.UseWatch := False;
    for I := 0 to 5 do
    begin
      It := Gear('p' + IntToStr(I), GEAR_SLOT_IDS[I], '', '', '', I + 1, False);
      AddRoll(It, 'minor', 'critical-hit-chance', 1, 20, True);
      L.Slots[I] := It;
      L.Filled[I] := True;
    end;
    Sc := ScoreLoadout(L, Cat, Req);
    AssertEquals('Plafond de critique à 60', 60, Sc.CritChance, 0.01);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.BrandBonusNeedsThreePieces;
var
  Cat: TCatalog;
  L2, L3: TLoadout;
  Req: TBuildRequest;
  S2, S3: TScore;
  I: Integer;
  It: TItem;
  W: TItem;
begin
  Cat := TinyCatalog;
  try
    Req := DefaultRequest;
    Req.UseWatch := False;
    W := Weapon('AR', 'assault-rifle', 50, 10000, 600, 30, 2, 50);
    L2 := EmptyLoadout;
    L3 := EmptyLoadout;
    for I := 0 to 5 do
    begin
      It := Gear('g' + IntToStr(I), GEAR_SLOT_IDS[I], '', '', '', I + 1, False);
      if I < 2 then
        It.BrandId := 'brand:fenris';
      L2.Slots[I] := It;
      L2.Filled[I] := True;
      It := Gear('h' + IntToStr(I), GEAR_SLOT_IDS[I], '', '', '', I + 10, False);
      if I < 3 then
        It.BrandId := 'brand:fenris';
      L3.Slots[I] := It;
      L3.Filled[I] := True;
    end;
    L2.Primary := W;
    L2.HasPrimary := True;
    L3.Primary := W;
    L3.HasPrimary := True;
    S2 := ScoreLoadout(L2, Cat, Req);
    S3 := ScoreLoadout(L3, Cat, Req);
    AssertTrue('3 pièces Fenris dépassent 2 pièces', S3.SustainDps > S2.SustainDps * 1.05);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.SetTalentRequiresFourPieces;
var
  Cat: TCatalog;
  L: TLoadout;
  Req: TBuildRequest;
  Sc: TScore;
  I: Integer;
  It: TItem;
begin
  Cat := TinyCatalog;
  try
    Req := DefaultRequest;
    Req.UseWatch := False;
    L := EmptyLoadout;
    for I := 0 to 2 do
    begin
      It := Gear('s' + IntToStr(I), GEAR_SLOT_IDS[I], '', 'set:striker', '', I + 1, False);
      L.Slots[I] := It;
      L.Filled[I] := True;
    end;
    Sc := ScoreLoadout(L, Cat, Req);
    AssertFalse('3 pièces n''activent pas le talent', TalentIsActive(Sc, 'Striker''s Gamble'));
    It := Gear('s3', GEAR_SLOT_IDS[3], '', 'set:striker', '', 4, False);
    L.Slots[3] := It;
    L.Filled[3] := True;
    Sc := ScoreLoadout(L, Cat, Req);
    AssertTrue('4 pièces activent Striker', TalentIsActive(Sc, 'Striker''s Gamble'));
    AssertTrue('L''amplification est appliquée', Sc.AmpFactor > 1.5);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.NinjaBikeCompletesSet;
var
  Cat: TCatalog;
  L: TLoadout;
  Req: TBuildRequest;
  Sc: TScore;
  I: Integer;
  It: TItem;
begin
  Cat := TinyCatalog;
  try
    Req := DefaultRequest;
    Req.UseWatch := False;
    L := EmptyLoadout;
    for I := 0 to 2 do
    begin
      It := Gear('s' + IntToStr(I), GEAR_SLOT_IDS[I], '', 'set:striker', '', I + 1, False);
      L.Slots[I] := It;
      L.Filled[I] := True;
    end;
    It := Gear('ninja', 'backpack', '', '', 'Resourceful', 9, True);
    L.Slots[GS_BACKPACK] := It;
    L.Filled[GS_BACKPACK] := True;
    { slots 0 and 1 are mask and chest, slot 2 is backpack which we overwrite. Need 3 striker besides backpack. }
    L := EmptyLoadout;
    It := Gear('sm', 'mask', '', 'set:striker', '', 1, False);
    L.Slots[GS_MASK] := It;
    L.Filled[GS_MASK] := True;
    It := Gear('sc', 'chest', '', 'set:striker', '', 2, False);
    L.Slots[GS_CHEST] := It;
    L.Filled[GS_CHEST] := True;
    It := Gear('sg', 'gloves', '', 'set:striker', '', 3, False);
    L.Slots[GS_GLOVES] := It;
    L.Filled[GS_GLOVES] := True;
    It := Gear('ninja', 'backpack', '', '', 'Resourceful', 9, True);
    L.Slots[GS_BACKPACK] := It;
    L.Filled[GS_BACKPACK] := True;
    Sc := ScoreLoadout(L, Cat, Req);
    AssertEquals('NinjaBike compte comme une 4e pièce', 4, PieceCount(L, 'set:striker', True));
    AssertTrue(TalentIsActive(Sc, 'Striker''s Gamble'));
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.CoreExerciseGrantsArmorToRedBuild;
var
  Cat: TCatalog;
  L: TLoadout;
  Req: TBuildRequest;
  Sc: TScore;
  I: Integer;
  It: TItem;
begin
  Cat := TinyCatalog;
  try
    Req := DefaultRequest;
    Req.UseWatch := False;
    L := EmptyLoadout;
    for I := 0 to 5 do
    begin
      It := Gear('r' + IntToStr(I), GEAR_SLOT_IDS[I], '', '', '', I + 1, False);
      if I = GS_CHEST then
        It.Talent := 'Core Exercise';
      AddRoll(It, 'core', 'weapon-damage', 1, 15, True);
      L.Slots[I] := It;
      L.Filled[I] := True;
    end;
    Sc := ScoreLoadout(L, Cat, Req);
    AssertTrue('Core Exercise ajoute de l''armure à un build rouge', Sc.Armor > 400000);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.SkillTierIsCapped;
var
  Cat: TCatalog;
  L: TLoadout;
  Req: TBuildRequest;
  Sc: TScore;
  I: Integer;
  It: TItem;
  P: TSpecPassive;
begin
  Cat := TinyCatalog;
  try
    P.SpecId := 'technician';
    P.StatId := 'skill-tier';
    P.Amount := 1;
    P.IsPercent := False;
    Cat.AddSpecPassive(P);
    Cat.Seal;
    Req := DefaultRequest;
    Req.UseWatch := False;
    Req.Specialization := 'technician';
    L := EmptyLoadout;
    for I := 0 to 5 do
    begin
      It := Gear('y' + IntToStr(I), GEAR_SLOT_IDS[I], '', '', '', I + 1, False);
      AddRoll(It, 'core', 'skill-tier', 1, 1, False);
      AddRoll(It, 'core', 'skill-tier', 2, 1, False);
      L.Slots[I] := It;
      L.Filled[I] := True;
    end;
    Sc := ScoreLoadout(L, Cat, Req);
    AssertEquals('Palier plafonné à 6', 6, Sc.SkillTier, 0.01);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.GlassCannonLowersTankScore;
var
  Cat: TCatalog;
  WithGC, Without: TLoadout;
  Req: TBuildRequest;
  A, B: TScore;
  It: TItem;
  I: Integer;
begin
  Cat := TinyCatalog;
  try
    Req := DefaultRequest;
    Req.Objective := 'tank';
    ApplyObjectivePreset(Req);
    Req.UseWatch := False;
    Without := EmptyLoadout;
    WithGC := EmptyLoadout;
    for I := 0 to 5 do
    begin
      It := Gear('b' + IntToStr(I), GEAR_SLOT_IDS[I], '', '', '', I + 1, False);
      AddRoll(It, 'core', 'armor', 1, 170000, False);
      Without.Slots[I] := It;
      Without.Filled[I] := True;
      if I = GS_CHEST then
        It.Talent := 'Glass Cannon';
      It.Uid := I + 20;
      WithGC.Slots[I] := It;
      WithGC.Filled[I] := True;
    end;
    A := ScoreLoadout(Without, Cat, Req);
    B := ScoreLoadout(WithGC, Cat, Req);
    AssertTrue('Glass Cannon réduit le score tank', B.TankPart < A.TankPart);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.OptimizerPrefersStriker;
var
  Cat: TCatalog;
  Pool: array of TItem;
  Req: TBuildRequest;
  Found: array of TOptResult;
  I: Integer;
  It: TItem;
  Saw: Boolean;
begin
  Cat := TinyCatalog;
  try
    SetLength(Pool, 0);
    for I := 0 to 3 do
    begin
      It := Gear('st' + IntToStr(I), GEAR_SLOT_IDS[I], '', 'set:striker', '', 100 + I, False);
      AddRoll(It, 'core', 'weapon-damage', 1, 15, True);
      AddRoll(It, 'minor', 'critical-hit-damage', 1, 12, True);
      SetLength(Pool, Length(Pool) + 1);
      Pool[High(Pool)] := It;
    end;
    for I := 0 to 5 do
    begin
      It := Gear('bad' + IntToStr(I), GEAR_SLOT_IDS[I], '', '', '', 200 + I, False);
      AddRoll(It, 'core', 'armor', 1, 10000, False);
      SetLength(Pool, Length(Pool) + 1);
      Pool[High(Pool)] := It;
    end;
    It := Weapon('AR', 'assault-rifle', 300, 40000, 700, 30, 2, 55);
    SetLength(Pool, Length(Pool) + 1);
    Pool[High(Pool)] := It;
    Req := DefaultRequest;
    Req.UseWatch := False;
    Req.UseBestWeaponMods := False;
    Found := Optimize(Cat, Pool, Req, 3, nil);
    AssertTrue('Un build est proposé', Length(Found) > 0);
    Saw := False;
    for I := 0 to High(Found) do
      if TalentIsActive(Found[I].Score, 'Striker''s Gamble') then
        Saw := True;
    if not Saw then
      AssertTrue('Le meilleur build active Striker, obtenu ' + IntToStr(Length(Found)) +
        ' score ' + FormatFloat('0.00', Found[0].Score.Total) + ' amp ' +
        FormatFloat('0.00', Found[0].Score.AmpFactor) + ' pieces ' +
        Found[0].Loadout.Slots[0].RefId + '/' + Found[0].Loadout.Slots[1].RefId + '/' +
        Found[0].Loadout.Slots[2].RefId + '/' + Found[0].Loadout.Slots[3].RefId, False);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.OptimizerKeepsLockedPiece;
var
  Cat: TCatalog;
  Pool: array of TItem;
  Req: TBuildRequest;
  Found: array of TOptResult;
  I: Integer;
  It: TItem;
begin
  Cat := TinyCatalog;
  try
    SetLength(Pool, 0);
    for I := 0 to 5 do
    begin
      It := Gear('n' + IntToStr(I), GEAR_SLOT_IDS[I], 'brand:grupo', '', '', 10 + I, False);
      AddRoll(It, 'core', 'weapon-damage', 1, 15, True);
      SetLength(Pool, Length(Pool) + 1);
      Pool[High(Pool)] := It;
    end;
    It := Gear('locked-knees', 'knees', '', '', '', 77, False);
    AddRoll(It, 'core', 'armor', 1, 50000, False);
    SetLength(Pool, Length(Pool) + 1);
    Pool[High(Pool)] := It;
    It := Weapon('AR', 'assault-rifle', 9, 10000, 600, 30, 2, 40);
    SetLength(Pool, Length(Pool) + 1);
    Pool[High(Pool)] := It;
    Req := DefaultRequest;
    Req.UseWatch := False;
    Req.LockedUid[GS_KNEES] := 77;
    Found := Optimize(Cat, Pool, Req, 1, nil);
    AssertTrue(Length(Found) > 0);
    AssertTrue(Found[0].Loadout.Filled[GS_KNEES]);
    AssertEquals(77, Found[0].Loadout.Slots[GS_KNEES].Uid);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.OptimizerRequiresSet;
var
  Cat: TCatalog;
  Pool: array of TItem;
  Req: TBuildRequest;
  Found: array of TOptResult;
  I: Integer;
  It: TItem;
begin
  Cat := TinyCatalog;
  try
    SetLength(Pool, 0);
    for I := 0 to 5 do
    begin
      It := Gear('st' + IntToStr(I), GEAR_SLOT_IDS[I], '', 'set:striker', '', 30 + I, False);
      AddRoll(It, 'core', 'weapon-damage', 1, 15, True);
      SetLength(Pool, Length(Pool) + 1);
      Pool[High(Pool)] := It;
      It := Gear('br' + IntToStr(I), GEAR_SLOT_IDS[I], 'brand:grupo', '', '', 40 + I, False);
      AddRoll(It, 'core', 'weapon-damage', 1, 15, True);
      SetLength(Pool, Length(Pool) + 1);
      Pool[High(Pool)] := It;
    end;
    It := Weapon('AR', 'assault-rifle', 8, 20000, 600, 30, 2, 40);
    SetLength(Pool, Length(Pool) + 1);
    Pool[High(Pool)] := It;
    Req := DefaultRequest;
    Req.UseWatch := False;
    Req.RequireSetId := 'set:striker';
    Found := Optimize(Cat, Pool, Req, 2, nil);
    if Length(Found) = 0 then
      Fail('Aucun build pour l''ensemble requis');
    AssertTrue('pièces striker ' + IntToStr(PieceCount(Found[0].Loadout, 'set:striker', True)) +
      ' ' + Found[0].Loadout.Slots[0].RefId, PieceCount(Found[0].Loadout, 'set:striker', True) >= 4);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.OptimizerAllowsOnlyOneExotic;
var
  Cat: TCatalog;
  Pool: array of TItem;
  Req: TBuildRequest;
  Found: array of TOptResult;
  I, Ex: Integer;
  It: TItem;
begin
  Cat := TinyCatalog;
  try
    SetLength(Pool, 0);
    for I := 0 to 5 do
    begin
      It := Gear('n' + IntToStr(I), GEAR_SLOT_IDS[I], 'brand:grupo', '', '', 50 + I, False);
      AddRoll(It, 'core', 'weapon-damage', 1, 15, True);
      SetLength(Pool, Length(Pool) + 1);
      Pool[High(Pool)] := It;
    end;
    It := Gear('exo-mask', 'mask', '', '', 'Coyote', 1, True);
    AddRoll(It, 'core', 'weapon-damage', 1, 15, True);
    SetLength(Pool, Length(Pool) + 1);
    Pool[High(Pool)] := It;
    It := Gear('exo-chest', 'chest', '', '', 'Glass Cannon', 2, True);
    AddRoll(It, 'core', 'weapon-damage', 1, 15, True);
    SetLength(Pool, Length(Pool) + 1);
    Pool[High(Pool)] := It;
    It := Weapon('AR', 'assault-rifle', 3, 20000, 600, 30, 2, 40);
    SetLength(Pool, Length(Pool) + 1);
    Pool[High(Pool)] := It;
    Req := DefaultRequest;
    Req.UseWatch := False;
    Found := Optimize(Cat, Pool, Req, 3, nil);
    AssertTrue(Length(Found) > 0);
    for I := 0 to High(Found) do
    begin
      Ex := 0;
      if Found[I].Loadout.Filled[GS_MASK] and Found[I].Loadout.Slots[GS_MASK].IsExotic then
        Inc(Ex);
      if Found[I].Loadout.Filled[GS_CHEST] and Found[I].Loadout.Slots[GS_CHEST].IsExotic then
        Inc(Ex);
      AssertTrue('Un seul exotique d''armure', Ex <= 1);
    end;
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.DominanceDetectsWorseCopy;
var
  A, B: TItem;
  Items: array[0..1] of TItem;
  Found: array of TDominance;
begin
  A := Gear('same', 'mask', 'brand:grupo', '', 'Obliterate', 1, False);
  B := A;
  B.Uid := 2;
  AddRoll(A, 'core', 'weapon-damage', 1, 10, True);
  AddRoll(A, 'minor', 'critical-hit-damage', 1, 6, True);
  AddRoll(B, 'core', 'weapon-damage', 1, 15, True);
  AddRoll(B, 'minor', 'critical-hit-damage', 1, 12, True);
  Items[0] := A;
  Items[1] := B;
  Found := FindDominated(Items);
  AssertTrue(Length(Found) >= 1);
  AssertEquals(1, Found[0].WorseUid);
  AssertEquals(2, Found[0].BetterUid);
end;

procedure TEngineTests.RecalSuggestsHigherWeightStat;
var
  Cat: TCatalog;
  It: TItem;
  Req: TBuildRequest;
  Hint: TRecalHint;
  Attr: TAttributeInfo;
begin
  Cat := TinyCatalog;
  try
    Attr.Id := 'critical-hit-chance-gear-minor';
    Attr.StatId := 'critical-hit-chance';
    Attr.RangeMin := 0;
    Attr.RangeMax := 6;
    Attr.IsPercent := True;
    Attr.Compatibility := 'gear-minor';
    Attr.Category := 'offensive';
    Cat.AddAttribute(Attr);
    Attr.Id := 'critical-hit-damage-gear-minor';
    Attr.StatId := 'critical-hit-damage';
    Attr.RangeMax := 12;
    Cat.AddAttribute(Attr);
    Cat.Seal;
    It := Gear('mask', 'mask', 'brand:grupo', '', '', 1, False);
    AddSpec(It, 'minor', 'type:gear-minor', 1);
    AddRoll(It, 'minor', 'critical-hit-chance', 1, 1, True);
    It.Rolls[0].AttributeId := 'critical-hit-chance-gear-minor';
    Req := DefaultRequest;
    Hint := SuggestRecal(It, Cat, Req);
    AssertTrue(Hint.HasHint);
    AssertEquals('critical-hit-damage-gear-minor', Hint.ToAttribute);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.SqlSplitterRespectsQuotes;
var
  Parts: TStringList;
begin
    Parts := SplitSqlScript('INSERT INTO t VALUES (''a;b'');' + LineEnding + 'SELECT 1;');
  try
    AssertEquals('nombre de requêtes', 2, Parts.Count);
    AssertTrue('contient a;b : [' + Parts[0] + ']', Pos('a;b', Parts[0]) > 0);
    AssertEquals('SELECT 1', Trim(Parts[1]));
  finally
    Parts.Free;
  end;
  Parts := SplitSqlScript('INSERT INTO t VALUES (''it''''s fine'');' + LineEnding + 'SELECT 2;');
  try
    AssertEquals(2, Parts.Count);
    AssertTrue('apostrophe échappée : [' + Parts[0] + ']', Pos('fine', Parts[0]) > 0);
  finally
    Parts.Free;
  end;
end;

procedure TEngineTests.NumbersAcceptDotAndComma;
var
  V: Double;
  Pct, HasValue: Boolean;
  Saved: Char;
  Mode, Ident, Excl: string;
begin
  Saved := DefaultFormatSettings.DecimalSeparator;
  try
    { Le réglage d'un Windows français, qui enregistrait 0 en version 1.0. }
    DefaultFormatSettings.DecimalSeparator := ',';
    AssertTrue(TryParseNumber('8.5%', V, Pct));
    AssertEquals(8.5, V, 0.0001);
    AssertTrue(Pct);
    AssertTrue(TryParseNumber('8,5', V, Pct));
    AssertEquals(8.5, V, 0.0001);
    ParseSlotSpec('fixed:some-attribute:12.5%', Mode, Ident, HasValue, V, Pct, Excl);
    AssertEquals('some-attribute', Ident);
    AssertEquals(12.5, V, 0.0001);
  finally
    DefaultFormatSettings.DecimalSeparator := Saved;
  end;
end;

function ModCatalog: TCatalog;
var
  M: TGearModInfo;
begin
  Result := TinyCatalog;
  M := Default(TGearModInfo);
  M.Id := 'critical-hit-chance-gear-mod';
  M.StatId := 'critical-hit-chance';
  M.RangeMax := 6;
  M.IsPercent := True;
  Result.AddGearMod(M);
  Result.Seal;
end;

procedure TEngineTests.GearModRollCountsItsStat;
var
  Cat: TCatalog;
  R: TRoll;
begin
  Cat := ModCatalog;
  try
    R := Default(TRoll);
    R.SlotKind := 'mod';
    R.AttributeId := 'critical-hit-chance-gear-mod';
    Cat.ResolveRoll(R);
    AssertEquals('critical-hit-chance', R.StatId);
    AssertTrue(R.IsPercent);
  finally
    Cat.Free;
  end;
end;

function DecimalItem: TItem;
begin
  Result := Gear('piece', 'mask', 'brand:grupo', '', '', 7, False);
  AddRoll(Result, 'mod', 'critical-hit-chance-gear-mod', 1, 5.5, True);
end;

procedure TEngineTests.JsonRoundTripKeepsDecimals;
var
  Cat: TCatalog;
  Back: TItemArray;
begin
  Cat := ModCatalog;
  try
    Cat.AddGear(Gear('piece', 'mask', 'brand:grupo', '', '', 0, False));
    Cat.Seal;
    Back := InventoryFromJson(InventoryToJson([DecimalItem]), Cat);
    AssertEquals(1, Length(Back));
    AssertEquals(5.5, Back[0].Rolls[0].Value, 0.0001);
    AssertEquals('critical-hit-chance', Back[0].Rolls[0].StatId);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.CsvRoundTripKeepsDecimals;
var
  Cat: TCatalog;
  Back: TItemArray;
  Path: string;
begin
  Cat := ModCatalog;
  Path := GetTempFileName;
  try
    InventoryToCsv([DecimalItem], Path);
    Back := InventoryFromCsv(Path, Cat);
    AssertEquals(1, Length(Back));
    AssertEquals(5.5, Back[0].Rolls[0].Value, 0.0001);
  finally
    DeleteFile(Path);
    Cat.Free;
  end;
end;

procedure TEngineTests.OptimizerFindsRequiredExoticGear;
var
  Cat: TCatalog;
  Pool: array of TItem;
  Req: TBuildRequest;
  Found: TOptResultArray;
  I: Integer;
begin
  Cat := TinyCatalog;
  try
    SetLength(Pool, 13);
    for I := 0 to 5 do
    begin
      Pool[I * 2] := Gear('good' + IntToStr(I), GEAR_SLOT_IDS[I], '', '', '', I * 2 + 1, False);
      AddRoll(Pool[I * 2], 'core', 'weapon-damage', 1, 15, True);
      Pool[I * 2 + 1] := Gear('weak' + IntToStr(I), GEAR_SLOT_IDS[I], '', '', '', I * 2 + 2, False);
    end;
    { L'exotique est la moins bonne pièce : seule la contrainte peut l'imposer. }
    Pool[1] := Gear('exotic', 'mask', '', '', '', 2, True);
    Pool[12] := Weapon('rifle', 'assault-rifle', 100, 40000, 600, 30, 2, 50);
    Req := DefaultRequest;
    Req.RequireExoticGear := True;
    Found := Optimize(Cat, Pool, Req, 1, nil);
    AssertEquals(1, Length(Found));
    AssertEquals('exotic', Found[0].Loadout.Slots[GS_MASK].Name);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.SidearmIsChosenByScore;
var
  Cat: TCatalog;
  Pool: array of TItem;
  Req: TBuildRequest;
  Found: TOptResultArray;
begin
  Cat := TinyCatalog;
  try
    SetLength(Pool, 4);
    Pool[0] := Gear('mask', 'mask', '', '', '', 1, False);
    Pool[1] := Weapon('rifle', 'assault-rifle', 2, 40000, 600, 30, 2, 50);
    Pool[2] := Weapon('a-weak-pistol', 'pistol', 3, 1000, 200, 10, 2, 0);
    Pool[2].SlotType := 'sidearm';
    Pool[3] := Weapon('strong-pistol', 'pistol', 4, 90000, 300, 10, 2, 0);
    Pool[3].SlotType := 'sidearm';
    Req := DefaultRequest;
    Found := Optimize(Cat, Pool, Req, 1, nil);
    AssertEquals(1, Length(Found));
    AssertEquals('strong-pistol', Found[0].Loadout.Sidearm.Name);
  finally
    Cat.Free;
  end;
end;

{ Six pièces ordinaires, deux exotiques d'armure, deux armes normales et deux
  exotiques, une arme de poing normale et une exotique. }
function RichPool: TItemArray;
var
  I: Integer;

  procedure Push(const It: TItem);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := It;
  end;

  procedure PushGear(const Name, Slot, Brand, SetId, Talent: string; Uid: Integer;
    Exotic: Boolean; const Core: string; Value: Double);
  var
    It: TItem;
  begin
    It := Gear(Name, Slot, Brand, SetId, Talent, Uid, Exotic);
    AddRoll(It, 'core', Core, 1, Value, Core = 'weapon-damage');
    Push(It);
  end;

  procedure PushWeapon(const Name, Cls, SlotType: string; Uid: Integer; Damage: Double;
    Exotic: Boolean);
  var
    It: TItem;
  begin
    It := Weapon(Name, Cls, Uid, Damage, 600, 30, 2, 40);
    It.SlotType := SlotType;
    It.IsExotic := Exotic;
    Push(It);
  end;

begin
  SetLength(Result, 0);
  for I := 0 to 5 do
  begin
    PushGear('n' + IntToStr(I), GEAR_SLOT_IDS[I], 'brand:grupo', '', '', 50 + I, False,
      'weapon-damage', 15);
    PushGear('blue' + IntToStr(I), GEAR_SLOT_IDS[I], '', '', '', 70 + I, False, 'armor', 170000);
  end;
  PushGear('exo-mask', 'mask', '', '', '', 1, True, 'weapon-damage', 40);
  PushGear('exo-chest', 'chest', '', '', 'Glass Cannon', 2, True, 'weapon-damage', 40);
  PushWeapon('AR', 'assault-rifle', 'main', 10, 20000, False);
  PushWeapon('SMG', 'smg', 'main', 11, 19000, False);
  PushWeapon('ExoA', 'lmg', 'main', 12, 40000, True);
  PushWeapon('ExoB', 'rifle', 'main', 13, 39000, True);
  PushWeapon('Pistol', 'pistol', 'sidearm', 14, 10000, False);
  PushWeapon('ExoPistol', 'pistol', 'sidearm', 15, 30000, True);
end;

function CountExotics(const L: TLoadout): Integer;
begin
  Result := ExoticGearCount(L) + ExoticWeaponCount(L);
end;

procedure TEngineTests.RifleTalentsNeedARifle;
var
  Ctx: TSynergyContext;
begin
  Ctx := Default(TSynergyContext);
  Ctx.Enabled := True;
  Ctx.WeaponClass := 'smg';
  AssertEquals(0.0, SynergyFactor('On Point', Ctx), 0.001);
  AssertEquals(0.0, SynergyFactor('Headache', Ctx), 0.001);
  Ctx.WeaponClass := 'rifle';
  AssertEquals(1.0, SynergyFactor('On Point', Ctx), 0.001);
  AssertEquals(0.0, SynergyFactor('Headache', Ctx), 0.001);
  Ctx.Enabled := False;
  AssertEquals(1.0, SynergyFactor('Headache', Ctx), 0.001);
end;

procedure TEngineTests.NeverMoreThanTwoExotics;
var
  Cat: TCatalog;
  Req: TBuildRequest;
  Found: TOptResultArray;
  I: Integer;
begin
  Cat := TinyCatalog;
  try
    Req := DefaultRequest;
    Req.UseWatch := False;
    Req.RequireExoticGear := True;
    Req.RequireExoticWeapon := True;
    Found := Optimize(Cat, RichPool, Req, 10, nil);
    AssertTrue(Length(Found) > 0);
    for I := 0 to High(Found) do
    begin
      AssertEquals('un exotique d''armure', 1, ExoticGearCount(Found[I].Loadout));
      AssertEquals('un exotique d''arme', 1, ExoticWeaponCount(Found[I].Loadout));
      AssertTrue(CountExotics(Found[I].Loadout) <= MAX_EXOTICS);
    end;
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.ForbiddenExoticsAreAbsent;
var
  Cat: TCatalog;
  Req: TBuildRequest;
  Found: TOptResultArray;
  I: Integer;
begin
  Cat := TinyCatalog;
  try
    Req := DefaultRequest;
    Req.ForbidExoticGear := True;
    Req.ForbidExoticWeapon := True;
    Found := Optimize(Cat, RichPool, Req, 5, nil);
    AssertTrue(Length(Found) > 0);
    for I := 0 to High(Found) do
      AssertEquals(0, CountExotics(Found[I].Loadout));
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.ExcludedAndLockedPiecesAreHonoured;
var
  Cat: TCatalog;
  Req: TBuildRequest;
  Found: TOptResultArray;
  I: Integer;
begin
  Cat := TinyCatalog;
  try
    Req := DefaultRequest;
    Req.LockedRef[GS_KNEES] := 'blue5';
    Req.LockedWeaponRef[0] := 'SMG';
    SetLength(Req.ExcludedRefs, 2);
    Req.ExcludedRefs[0] := 'exo-mask';
    Req.ExcludedRefs[1] := 'n2';
    Found := Optimize(Cat, RichPool, Req, 5, nil);
    AssertTrue(Length(Found) > 0);
    for I := 0 to High(Found) do
    begin
      AssertEquals('blue5', Found[I].Loadout.Slots[GS_KNEES].RefId);
      AssertEquals('SMG', Found[I].Loadout.Primary.RefId);
      AssertTrue(Found[I].Loadout.Slots[GS_MASK].RefId <> 'exo-mask');
      AssertTrue(Found[I].Loadout.Slots[GS_BACKPACK].RefId <> 'n2');
    end;
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.WeaponClassIsHonoured;
var
  Cat: TCatalog;
  Req: TBuildRequest;
  Found: TOptResultArray;
begin
  Cat := TinyCatalog;
  try
    Req := DefaultRequest;
    Req.WeaponClass[0] := 'smg';
    Req.WeaponClass[1] := 'assault-rifle';
    Found := Optimize(Cat, RichPool, Req, 3, nil);
    AssertTrue(Length(Found) > 0);
    AssertEquals('smg', Found[0].Loadout.Primary.WeaponClass);
    AssertEquals('assault-rifle', Found[0].Loadout.Secondary.WeaponClass);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.StatMinimumIsHonoured;
var
  Cat: TCatalog;
  Req: TBuildRequest;
  Found: TOptResultArray;
  I: Integer;
begin
  Cat := TinyCatalog;
  try
    Req := DefaultRequest;
    Req.UseWatch := False;
    { Quatre pièces bleues au moins, alors que l'objectif DPS préfère le rouge. }
    Req.MinArmor := 600000;
    Found := Optimize(Cat, RichPool, Req, 3, nil);
    AssertTrue(Length(Found) > 0);
    for I := 0 to High(Found) do
      AssertTrue(Found[I].Score.Armor >= 600000);
    Req.MinArmor := 90000000;
    AssertEquals(0, Length(Optimize(Cat, RichPool, Req, 3, nil)));
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.TwoLockedExoticsAreExplained;
var
  Cat: TCatalog;
  Req: TBuildRequest;
  Messages: TStringList;
begin
  Cat := TinyCatalog;
  Messages := TStringList.Create;
  try
    Req := DefaultRequest;
    Req.LockedRef[GS_MASK] := 'exo-mask';
    Req.LockedRef[GS_CHEST] := 'exo-chest';
    AssertEquals(0, Length(Optimize(Cat, RichPool, Req, 3, nil)));
    DiagnoseRequest(Cat, RichPool, Req, Messages);
    AssertTrue(Pos('exotiques d''armure', Messages.Text) > 0);
  finally
    Messages.Free;
    Cat.Free;
  end;
end;

procedure TEngineTests.AlternativesListOtherPieces;
var
  Cat: TCatalog;
  Req: TBuildRequest;
  Found: TOptResultArray;
  Others: TAlternativeArray;
  I: Integer;
begin
  Cat := TinyCatalog;
  try
    Req := DefaultRequest;
    Found := Optimize(Cat, RichPool, Req, 1, nil);
    AssertEquals(1, Length(Found));
    Others := FindAlternatives(Cat, RichPool, Req, Found[0].Loadout, GS_MASK, 5);
    AssertTrue(Length(Others) > 0);
    for I := 0 to High(Others) do
      AssertTrue(Others[I].Item.RefId <> Found[0].Loadout.Slots[GS_MASK].RefId);
    { Un seul exotique d'armure : quand le gilet en porte un, le masque exotique est écarté. }
    Found[0].Loadout.Slots[GS_CHEST].IsExotic := True;
    Others := FindAlternatives(Cat, RichPool, Req, Found[0].Loadout, GS_MASK, 0);
    for I := 0 to High(Others) do
      AssertFalse(Others[I].Item.IsExotic);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.SetPieceCountIsHonoured;
var
  Cat: TCatalog;
  Req: TBuildRequest;
  Pool: TItemArray;
  Found: TOptResultArray;
  I, N: Integer;
begin
  Cat := TinyCatalog;
  try
    Pool := RichPool;
    for I := 0 to 1 do
    begin
      N := Length(Pool);
      SetLength(Pool, N + 1);
      Pool[N] := Gear('set' + IntToStr(I), GEAR_SLOT_IDS[I + 3], '', 'set:test', '', 90 + I, False);
    end;
    Req := DefaultRequest;
    Req.RequireSetId := 'set:test';
    Req.RequireSetPieces := 2;
    Found := Optimize(Cat, Pool, Req, 3, nil);
    AssertTrue(Length(Found) > 0);
    AssertTrue(PieceCount(Found[0].Loadout, 'set:test', True) >= 2);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.ProfileRoundTrips;
var
  Saved, Loaded: TBuildRequest;
  Count: Integer;
  FromReference: Boolean;
  FileName: string;
begin
  Saved := DefaultRequest;
  Saved.Objective := 'custom';
  Saved.WDps := 0.75;
  Saved.MinCritChance := 42.5;
  Saved.HeadshotCapPct := 30;
  Saved.NoSynergy := True;
  Saved.WeaponClass[1] := 'rifle';
  Saved.RequiredTalent[1] := 'Obliterate';
  SetLength(Saved.ExcludedRefs, 2);
  Saved.ExcludedRefs[0] := 'gear:a';
  Saved.ExcludedRefs[1] := 'weapon:b';
  FileName := GetTempFileName;
  try
    SaveProfile(FileName, Saved, 10, True);
    LoadProfile(FileName, Loaded, Count, FromReference);
  finally
    DeleteFile(FileName);
  end;
  AssertEquals('custom', Loaded.Objective);
  AssertEquals(0.75, Loaded.WDps, 1E-9);
  AssertEquals(42.5, Loaded.MinCritChance, 1E-9);
  AssertEquals(30, Loaded.HeadshotCapPct);
  AssertTrue(Loaded.NoSynergy);
  AssertEquals('rifle', Loaded.WeaponClass[1]);
  AssertEquals('Obliterate', Loaded.RequiredTalent[1]);
  AssertEquals(2, Length(Loaded.ExcludedRefs));
  AssertEquals('weapon:b', Loaded.ExcludedRefs[1]);
  AssertEquals(10, Count);
  AssertTrue(FromReference);
end;

procedure TEngineTests.GearAffinityFollowsBrandBonus;
var
  Cat: TCatalog;
  L: TLoadout;
  I: Integer;
begin
  Cat := TinyCatalog;
  try
    L := EmptyLoadout;
    for I := 0 to 5 do
    begin
      L.Slots[I] := Gear('g' + IntToStr(I), GEAR_SLOT_IDS[I], 'brand:grupo', '', '', I + 1, False);
      L.Filled[I] := True;
    end;
    AssertEquals('aucune classe', '', GearWeaponAffinity(L, Cat));
    for I := 0 to 2 do
      L.Slots[I].BrandId := 'brand:fenris';
    AssertEquals('3 pièces Fenris', 'assault-rifle', GearWeaponAffinity(L, Cat));
    L.Slots[0].BrandId := 'brand:grupo';
    AssertEquals('bonus Fenris inactif', '', GearWeaponAffinity(L, Cat));
    AddRoll(L.Slots[4], 'minor', 'smg-damage', 2, 10, True);
    AssertEquals('attribut de classe', 'smg', GearWeaponAffinity(L, Cat));
  finally
    Cat.Free;
  end;
end;

{ Une arme brute bien plus forte ne doit pas remplacer le fusil d'assaut que
  réclament trois pièces Fenris. }
procedure TEngineTests.WeaponFollowsClassBrand;
var
  Cat: TCatalog;
  Req: TBuildRequest;
  Found: TOptResultArray;
  Pool: TItemArray;
  I, Checked: Integer;
  It: TItem;

  procedure Push(const X: TItem);
  begin
    SetLength(Pool, Length(Pool) + 1);
    Pool[High(Pool)] := X;
  end;

begin
  Cat := TinyCatalog;
  try
    SetLength(Pool, 0);
    for I := 0 to 5 do
    begin
      It := Gear('fen' + IntToStr(I), GEAR_SLOT_IDS[I], 'brand:fenris', '', '', 10 + I, False);
      AddRoll(It, 'core', 'weapon-damage', 1, 15, True);
      Push(It);
    end;
    It := Weapon('AR', 'assault-rifle', 30, 20000, 600, 30, 2, 40);
    Push(It);
    It := Weapon('Sniper', 'marksman-rifle', 31, 300000, 50, 5, 3, 100);
    It.IsExotic := True;
    Push(It);
    Req := DefaultRequest;
    Req.UseWatch := False;
    Found := Optimize(Cat, Pool, Req, 3, nil);
    AssertTrue(Length(Found) > 0);
    Checked := 0;
    for I := 0 to High(Found) do
      if PieceCount(Found[I].Loadout, 'brand:fenris', False) >= 3 then
      begin
        Inc(Checked);
        AssertEquals('arme principale', 'assault-rifle', Found[I].Loadout.Primary.WeaponClass);
      end;
    AssertTrue('au moins un build Fenris', Checked > 0);
  finally
    Cat.Free;
  end;
end;

procedure TEngineTests.ResultsSpanWeaponClasses;
var
  Cat: TCatalog;
  Req: TBuildRequest;
  Found: TOptResultArray;
  I: Integer;
  Classes: string;
begin
  Cat := TinyCatalog;
  try
    Req := DefaultRequest;
    Found := Optimize(Cat, RichPool, Req, 5, nil);
    AssertTrue(Length(Found) > 1);
    Classes := '|';
    for I := 0 to High(Found) do
    begin
      if I > 0 then
        AssertTrue('triés par score', Found[I].Score.Total <= Found[I - 1].Score.Total + 0.0001);
      if Pos('|' + Found[I].Loadout.Primary.WeaponClass + '|', Classes) = 0 then
        Classes := Classes + Found[I].Loadout.Primary.WeaponClass + '|';
    end;
    AssertTrue('plusieurs classes : ' + Classes, Length(Classes.Split(['|'], TStringSplitOptions.ExcludeEmpty)) >= 2);
  finally
    Cat.Free;
  end;
end;

{ La charge du Nemesis est un délai avant chaque tir : 50 coups/min avec une
  seconde de charge deviennent 27,3 coups/min. }
procedure TEngineTests.ChargedShotSlowsFireRate;
var
  Cat: TCatalog;
  L: TLoadout;
  Req: TBuildRequest;
  Plain, Charged: TScore;
begin
  Cat := TinyCatalog;
  try
    Req := DefaultRequest;
    Req.UseWatch := False;
    L := EmptyLoadout;
    L.Primary := Weapon('Nemesis', 'marksman-rifle', 1, 900000, 50, 5, 3, 0);
    L.HasPrimary := True;
    Plain := ScoreLoadout(L, Cat, Req);
    L.Primary.Talent := 'Electromagnetic Accelerator';
    Charged := ScoreLoadout(L, Cat, Req);
    AssertEquals(Plain.BurstDps * (60 / (60 / 50 + 1)) / 50, Charged.BurstDps, 1);
    AssertTrue(Charged.SustainDps < Plain.SustainDps * 0.75);
    AssertEquals(1.0, ChargeTime('Electromagnetic Accelerator'), 0.0001);
    AssertEquals(0.0, ChargeTime('Strained'), 0.0001);
  finally
    Cat.Free;
  end;
end;

initialization
  RegisterTest(TEngineTests);
end.
