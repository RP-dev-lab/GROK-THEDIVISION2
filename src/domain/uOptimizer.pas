unit uOptimizer;

{ Recherche de builds : faisceau emplacement par emplacement, amorces
  (ensembles, marques, exotiques, classes d'arme), amélioration locale, puis
  choix des armes et affinage. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, uModels, uCatalog, uScoring, uConstraints;

type
  TOptProgress = procedure(Pct: Integer; const Msg: string) of object;

  TOptResult = record
    Loadout: TLoadout;
    Score: TScore;
    SkillReason: string;
  end;
  TOptResultArray = array of TOptResult;

  TAlternative = record
    Item: TItem;
    Delta: Double;      { écart de score par rapport au build affiché }
    Respects: Boolean;  { le build ainsi modifié respecte encore la demande }
  end;
  TAlternativeArray = array of TAlternative;

function Optimize(Cat: TCatalog; const Pool: array of TItem; const ReqIn: TBuildRequest;
  MaxResults: Integer; Progress: TOptProgress): TOptResultArray;
function LoadoutRespects(const L: TLoadout; const Req: TBuildRequest): Boolean;
{ Classe d'arme vers laquelle l'armure pousse : bonus de marque, attributs et
  talents propres à une classe. Vide si l'armure ne favorise aucune classe. }
function GearWeaponAffinity(const L: TLoadout; Cat: TCatalog): string;
{ Meilleurs remplacements possibles à une position (0 à 5 = armure, 6 à 8 = armes). }
function FindAlternatives(Cat: TCatalog; const Pool: array of TItem; const ReqIn: TBuildRequest;
  const L: TLoadout; Position, Count: Integer): TAlternativeArray;

implementation

uses
  Math, uSynergy, uTuning, uTargetPool;

function ClassOfDamageStat(const StatId: string): string;
begin
  if StatId = 'assault-rifle-damage' then Exit('assault-rifle');
  if StatId = 'lmg-damage' then Exit('lmg');
  if StatId = 'smg-damage' then Exit('smg');
  if StatId = 'rifle-damage' then Exit('rifle');
  if StatId = 'marksman-rifle-damage' then Exit('marksman-rifle');
  if StatId = 'shotgun-damage' then Exit('shotgun');
  Result := '';
end;

function GearWeaponAffinity(const L: TLoadout; Cat: TCatalog): string;
const
  CLASSES: array[0..5] of string = ('assault-rifle', 'lmg', 'smg', 'rifle',
    'marksman-rifle', 'shotgun');
  TALENT_WEIGHT = 15;   { un talent lié à une classe pèse comme un bonus de marque }
var
  Weight: array[0..5] of Double;
  Seen: string;
  I, R, P, Count: Integer;
  Bag: TBonusBag;
  Info: TGearSetInfo;
  Best: Double;

  procedure Add(const Cls: string; Amount: Double);
  var
    K: Integer;
  begin
    for K := 0 to High(CLASSES) do
      if CLASSES[K] = Cls then
        Weight[K] := Weight[K] + Amount;
  end;

begin
  Result := '';
  for I := 0 to High(Weight) do
    Weight[I] := 0;
  Seen := '|';
  for I := 0 to 5 do
  begin
    if not L.Filled[I] then
      Continue;
    for R := 0 to High(L.Slots[I].Rolls) do
      Add(ClassOfDamageStat(L.Slots[I].Rolls[R].StatId), L.Slots[I].Rolls[R].Value);
    Add(RequiredWeaponClass(L.Slots[I].Talent), TALENT_WEIGHT);
    { bonus de marque ou d'ensemble, une fois par groupe }
    if (L.Slots[I].SetId <> '') and (Pos('|S' + L.Slots[I].SetId + '|', Seen) = 0) then
    begin
      Seen := Seen + 'S' + L.Slots[I].SetId + '|';
      Count := PieceCount(L, L.Slots[I].SetId, True);
      Bag := Cat.BonusesOf('gearset', L.Slots[I].SetId);
      if Bag <> nil then
        for P := 0 to High(Bag.Items) do
          if Count >= Bag.Items[P].Pieces then
            Add(ClassOfDamageStat(Bag.Items[P].StatId), Bag.Items[P].Amount);
      Info := Cat.SetById(L.Slots[I].SetId);
      if Count >= 4 then
        Add(RequiredWeaponClass(Info.Talent4), TALENT_WEIGHT);
    end
    else if (L.Slots[I].SetId = '') and (L.Slots[I].BrandId <> '') and
       (Pos('|B' + L.Slots[I].BrandId + '|', Seen) = 0) then
    begin
      Seen := Seen + 'B' + L.Slots[I].BrandId + '|';
      Count := PieceCount(L, L.Slots[I].BrandId, False);
      Bag := Cat.BonusesOf('brand', L.Slots[I].BrandId);
      if Bag <> nil then
        for P := 0 to High(Bag.Items) do
          if Count >= Bag.Items[P].Pieces then
            Add(ClassOfDamageStat(Bag.Items[P].StatId), Bag.Items[P].Amount);
    end;
  end;
  Best := 0;
  for I := 0 to High(CLASSES) do
    if Weight[I] > Best + 0.0001 then
    begin
      Best := Weight[I];
      Result := CLASSES[I];
    end;
end;

function UidUses(const L: TLoadout; Uid: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  if Uid = 0 then
    Exit;
  for I := 0 to 5 do
    if L.Filled[I] and (L.Slots[I].Uid = Uid) then
      Inc(Result);
  if L.HasPrimary and (L.Primary.Uid = Uid) then
    Inc(Result);
  if L.HasSecondary and (L.Secondary.Uid = Uid) then
    Inc(Result);
  if L.HasSidearm and (L.Sidearm.Uid = Uid) then
    Inc(Result);
end;

function SlotLocked(const Req: TBuildRequest; Slot: Integer): Boolean;
begin
  Result := (Req.LockedUid[Slot] <> 0) or (Req.LockedRef[Slot] <> '');
end;

function MatchesLock(const Req: TBuildRequest; Slot: Integer; const It: TItem): Boolean;
begin
  if Req.LockedUid[Slot] <> 0 then
    Exit(It.Uid = Req.LockedUid[Slot]);
  if Req.LockedRef[Slot] <> '' then
    Exit(It.RefId = Req.LockedRef[Slot]);
  Result := True;
end;

function CanPlaceGear(const L: TLoadout; const It: TItem; Slot: Integer; const Req: TBuildRequest): Boolean;
var
  Qty: Integer;
begin
  Result := False;
  if (Slot < 0) or (Slot > 5) then
    Exit;
  if not MatchesLock(Req, Slot, It) then
    Exit;
  if It.IsExotic and (ExoticGearCount(L) >= 1) then
    Exit;
  Qty := It.Quantity;
  if Qty < 1 then
    Qty := 1;
  if UidUses(L, It.Uid) >= Qty then
    Exit;
  Result := True;
end;

function WeaponRespects(const W: TItem; Has: Boolean; const Req: TBuildRequest; Index: Integer): Boolean;
begin
  Result := True;
  if (Req.LockedWeaponRef[Index] <> '') and (not Has or (W.RefId <> Req.LockedWeaponRef[Index])) then
    Exit(False);
  if (Index < 2) and (Req.WeaponClass[Index] <> '') and (Req.LockedWeaponRef[Index] = '') and
     (not Has or (W.WeaponClass <> Req.WeaponClass[Index])) then
    Exit(False);
end;

function IsRefused(const It: TItem; const Req: TBuildRequest): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Req.ExcludedRefs) do
    if Req.ExcludedRefs[I] = It.RefId then
      Exit(True);
  Result := Req.ForbidNamed and It.IsNamed;
end;

function LoadoutRespects(const L: TLoadout; const Req: TBuildRequest): Boolean;
var
  I, ExGear, ExWeap: Integer;
begin
  ExGear := ExoticGearCount(L);
  ExWeap := ExoticWeaponCount(L);
  { Au plus un exotique d'armure et un exotique d'arme : deux en tout. }
  if (ExGear > 1) or (ExWeap > 1) or (ExGear + ExWeap > MAX_EXOTICS) then
    Exit(False);
  if Req.ForbidExoticGear and (ExGear > 0) then
    Exit(False);
  if Req.ForbidExoticWeapon and (ExWeap > 0) then
    Exit(False);
  if Req.RequireExoticWeapon and (ExWeap < 1) then
    Exit(False);
  if ArmorDeficit(L, Req) > 0 then
    Exit(False);
  for I := 0 to 5 do
  begin
    if SlotLocked(Req, I) and (not L.Filled[I] or not MatchesLock(Req, I, L.Slots[I])) then
      Exit(False);
    if L.Filled[I] and IsRefused(L.Slots[I], Req) then
      Exit(False);
    if (Req.RequiredTalent[I] <> '') and
       (not L.Filled[I] or not SameText(L.Slots[I].Talent, Req.RequiredTalent[I])) then
      Exit(False);
  end;
  if not WeaponRespects(L.Primary, L.HasPrimary, Req, 0) then
    Exit(False);
  if not WeaponRespects(L.Secondary, L.HasSecondary, Req, 1) then
    Exit(False);
  if not WeaponRespects(L.Sidearm, L.HasSidearm, Req, 2) then
    Exit(False);
  if (L.HasPrimary and IsRefused(L.Primary, Req)) or
     (L.HasSecondary and IsRefused(L.Secondary, Req)) or
     (L.HasSidearm and IsRefused(L.Sidearm, Req)) then
    Exit(False);
  if (Req.RequiredWeaponTalent <> '') and
     (not L.HasPrimary or not SameText(L.Primary.Talent, Req.RequiredWeaponTalent)) then
    Exit(False);
  Result := True;
end;

function CheapWorth(const It: TItem; Cat: TCatalog; const Req: TBuildRequest): Double;
var
  I: Integer;
begin
  Result := TalentObjectivePower(Cat, It.Talent, Req);
  for I := 0 to High(It.Rolls) do
    Result := Result + RollWorth(Req, It.Rolls[I].StatId, It.Rolls[I].Value, It.Rolls[I].IsPercent);
  if It.SetId <> '' then
    Result := Result + 2;
  if It.Kind = 'weapon' then
    Result := It.BaseDamage * It.Rpm / 1000 + Result;
end;

type
  TPartial = record
    L: TLoadout;
    Rank: Double;
    Probe: Integer;     { arme principale utilisée pour juger l'armure }
  end;
  TPartialDyn = array of TPartial;
  TItemDyn = array of TItem;

function Optimize(Cat: TCatalog; const Pool: array of TItem; const ReqIn: TBuildRequest;
  MaxResults: Integer; Progress: TOptProgress): TOptResultArray;

const
  BEAM_WIDTH = 22;
  BRANCH = 6;
  WEAPON_CANDIDATES = 40;
  SEEDS_KEPT = 24;
  SLOT_ORDER: array[0..5] of Integer = (1, 2, 0, 4, 3, 5);

var
  Req: TBuildRequest;
  BySlot: array[0..5] of TItemDyn;
  Primaries, Seconds, Sides: TItemDyn;
  { Valeur rapide de chaque pièce et ordre décroissant : calculés une seule fois. }
  SlotWorth: array[0..5] of array of Double;
  SlotOrdered: array[0..5] of array of Integer;
  PrimOrder, SecOrder, SideOrder: array of Integer;
  DefaultProbe, CurProbe: Integer;
  Beam, NextBeam, Seeds: TPartialDyn;
  BeamN, NextN, SeedN: Integer;
  I, S, Slot, B, C, GearN: Integer;
  Counts: array[0..5] of Integer;
  Cand: TItem;
  Trial: TLoadout;
  Finals: array of TOptResult;
  FinalN: Integer;

  procedure Note(Pct: Integer; const Msg: string);
  begin
    if Assigned(Progress) then
      Progress(Pct, Msg);
  end;

  function Lookahead(const L: TLoadout): Double;
  var
    I, C: Integer;
    Seen: array of string;
    Found: Boolean;
    J: Integer;
    Info: TGearSetInfo;
    Power: Double;
  begin
    Result := 0;
    SetLength(Seen, 0);
    for I := 0 to 5 do
      if L.Filled[I] and (L.Slots[I].SetId <> '') then
      begin
        Found := False;
        for J := 0 to High(Seen) do
          if Seen[J] = L.Slots[I].SetId then
            Found := True;
        if Found then
          Continue;
        SetLength(Seen, Length(Seen) + 1);
        Seen[High(Seen)] := L.Slots[I].SetId;
        C := PieceCount(L, L.Slots[I].SetId, True);
        if C < 4 then
        begin
          Info := Cat.SetById(L.Slots[I].SetId);
          Power := TalentObjectivePower(Cat, Info.Talent4, Req);
          { Petite impulsion seulement : le score réel du bonus à 4 pièces doit rester gagnant. }
          Result := Result + Power * (C / 4) * 0.02;
        end;
      end;
  end;

  { Ajoute l'arme témoin : la valeur d'une armure dépend de l'arme portée. }
  function WithProbe(const L: TLoadout): TLoadout;
  begin
    Result := L;
    if (CurProbe >= 0) and (CurProbe <= High(Primaries)) and not Result.HasPrimary then
    begin
      Result.Primary := Primaries[CurProbe];
      Result.HasPrimary := True;
    end;
  end;

  function RankOf(const L: TLoadout): Double;
  begin
    Result := ScoreLoadout(WithProbe(L), Cat, Req, False).Total + Lookahead(L);
  end;

  { Le manque pèse bien plus lourd que le score : un build conforme passe toujours devant.
    Les cœurs libres sont d'abord recolorés comme ils le seraient à la fin. }
  function RankFull(const L: TLoadout): Double;
  var
    Sc: TScore;
    T: TLoadout;
  begin
    T := WithProbe(L);
    ColourCores(Cat, Req, T);
    Sc := ScoreLoadout(T, Cat, Req, False);
    Result := Sc.Total + Lookahead(L) - 1E6 * (ArmorDeficit(T, Req) + StatDeficit(Sc, Req));
  end;

  procedure ConsiderFull(var Dest: TPartialDyn; var DestN: Integer; const L: TLoadout);
  begin
    if DestN > High(Dest) then
      SetLength(Dest, DestN + 16);
    Dest[DestN].L := L;
    Dest[DestN].Probe := CurProbe;
    Dest[DestN].Rank := RankFull(L);
    Inc(DestN);
  end;

  procedure Consider(var Dest: TPartialDyn; var DestN: Integer; const L: TLoadout);
  begin
    if DestN > High(Dest) then
      SetLength(Dest, DestN + 16);
    Dest[DestN].L := L;
    Dest[DestN].Probe := CurProbe;
    Dest[DestN].Rank := RankOf(L);
    Inc(DestN);
  end;

  procedure KeepBest(var Arr: TPartialDyn; var N: Integer; Limit: Integer);
  var
    I, J: Integer;
    Tmp: TPartial;
  begin
    for I := 0 to N - 2 do
      for J := I + 1 to N - 1 do
        if Arr[J].Rank > Arr[I].Rank then
        begin
          Tmp := Arr[I];
          Arr[I] := Arr[J];
          Arr[J] := Tmp;
        end;
    if N > Limit then
      N := Limit;
  end;

  { Meilleure pièce d'un emplacement selon le pré-tri, parmi celles d'une marque
    (ou quelconques si BrandId est vide). Renvoie False si aucune ne convient. }
  function PlaceBest(var L: TLoadout; Slot: Integer; const BrandId: string): Boolean;
  var
    I, K: Integer;
  begin
    for I := 0 to High(SlotOrdered[Slot]) do
    begin
      K := SlotOrdered[Slot][I];
      if (BrandId <> '') and (BySlot[Slot][K].BrandId <> BrandId) then
        Continue;
      if CanPlaceGear(L, BySlot[Slot][K], Slot, Req) then
      begin
        L.Slots[Slot] := BySlot[Slot][K];
        L.Filled[Slot] := True;
        Exit(True);
      end;
    end;
    Result := False;
  end;

  { Meilleure arme témoin d'une classe (le fusil de précision vaut aussi pour
    « fusil »). Renvoie l'arme témoin habituelle si aucune ne convient. }
  function ProbeForClass(const WeaponClass: string): Integer;
  var
    I, K: Integer;
  begin
    Result := DefaultProbe;
    if WeaponClass = '' then
      Exit;
    for I := 0 to High(PrimOrder) do
    begin
      K := PrimOrder[I];
      if (not Primaries[K].IsExotic) and ((Primaries[K].WeaponClass = WeaponClass) or
         ((WeaponClass = 'rifle') and (Primaries[K].WeaponClass = 'marksman-rifle'))) then
        Exit(K);
    end;
  end;

  { Le faisceau seul rate des combinaisons qui demandent de changer plusieurs
    pièces d'un coup : un exotique précis, ou trois pièces d'une même marque. }
  procedure PlaceExoticSeeds(const Base: TLoadout);
  var
    Slot, Other, I: Integer;
    L: TLoadout;
  begin
    for Slot := 0 to 5 do
    begin
      if SlotLocked(Req, Slot) then
        Continue;
      for I := 0 to High(BySlot[Slot]) do
      begin
        if not BySlot[Slot][I].IsExotic then
          Continue;
        L := Base;
        L.Filled[Slot] := False;
        L.Slots[Slot] := EmptyItem;
        for Other := 0 to 5 do
          if (Other <> Slot) and L.Filled[Other] and L.Slots[Other].IsExotic then
          begin
            L.Filled[Other] := False;
            L.Slots[Other] := EmptyItem;
            L.Slots[Slot] := BySlot[Slot][I];
            L.Filled[Slot] := True;
            PlaceBest(L, Other, '');
            L.Filled[Slot] := False;
            L.Slots[Slot] := EmptyItem;
          end;
        if not CanPlaceGear(L, BySlot[Slot][I], Slot, Req) then
          Continue;
        L.Slots[Slot] := BySlot[Slot][I];
        L.Filled[Slot] := True;
        ConsiderFull(Seeds, SeedN, L);
      end;
    end;
  end;

  procedure PlaceBrandSeed(const Base: TLoadout; const BrandId: string);
  var
    Slot, Placed: Integer;
    L: TLoadout;
  begin
    L := Base;
    Placed := PieceCount(L, BrandId, False);
    for Slot := 0 to 5 do
    begin
      if Placed >= 3 then
        Break;
      if SlotLocked(Req, Slot) or (L.Filled[Slot] and (L.Slots[Slot].BrandId = BrandId)) then
        Continue;
      { Gilet et sac gardent leur talent : on les remplace en dernier. }
      if (Slot = GS_CHEST) or (Slot = GS_BACKPACK) then
        Continue;
      if PlaceBest(L, Slot, BrandId) then
        Inc(Placed);
    end;
    ConsiderFull(Seeds, SeedN, L);
  end;

  procedure PlaceSetSeed(const SetId: string);
  var
    L: TLoadout;
    Slot, I, Placed, BestI: Integer;
    Best: Double;
  begin
    { Un talent d'ensemble lié à une arme (fusil, précision) se juge avec elle. }
    CurProbe := ProbeForClass(RequiredWeaponClass(Cat.SetById(SetId).Talent4));
    L := EmptyLoadout;
    Placed := 0;
    for Slot := 0 to 5 do
    begin
      if Placed >= 4 then
        Break;
      Best := -1E30;
      BestI := -1;
      for I := 0 to High(BySlot[Slot]) do
        if (BySlot[Slot][I].SetId = SetId) and CanPlaceGear(L, BySlot[Slot][I], Slot, Req) then
          if SlotWorth[Slot][I] > Best then
          begin
            Best := SlotWorth[Slot][I];
            BestI := I;
          end;
      if BestI >= 0 then
      begin
        L.Slots[Slot] := BySlot[Slot][BestI];
        L.Filled[Slot] := True;
        Inc(Placed);
      end;
    end;
    if Placed >= 4 then
    begin
      for Slot := 0 to 5 do
        if not L.Filled[Slot] then
          PlaceBest(L, Slot, '');
      ConsiderFull(Seeds, SeedN, L);
    end;
    CurProbe := DefaultProbe;
  end;

  { Amorce qui remplit d'abord les ensembles et marques exigés. }
  procedure PlaceRequiredGroups;
  var
    L: TLoadout;

    procedure Fill(const Id: string; IsSet: Boolean; Wanted: Integer);
    var
      Slot, I, K: Integer;
    begin
      if Id = '' then
        Exit;
      for Slot := 0 to 5 do
      begin
        if PieceCount(L, Id, IsSet) >= Wanted then
          Exit;
        if L.Filled[Slot] then
          Continue;
        for I := 0 to High(SlotOrdered[Slot]) do
        begin
          K := SlotOrdered[Slot][I];
          if IsSet and (BySlot[Slot][K].SetId <> Id) then
            Continue;
          if (not IsSet) and (BySlot[Slot][K].BrandId <> Id) then
            Continue;
          if CanPlaceGear(L, BySlot[Slot][K], Slot, Req) then
          begin
            L.Slots[Slot] := BySlot[Slot][K];
            L.Filled[Slot] := True;
            Break;
          end;
        end;
      end;
    end;

  var
    Slot: Integer;
  begin
    if (Req.RequireSetId = '') and (Req.RequireSet2Id = '') and (Req.RequireBrandId = '') and
       (Req.RequireBrand2Id = '') then
      Exit;
    L := EmptyLoadout;
    Fill(Req.RequireSetId, True, EffectiveSetPieces(Req));
    Fill(Req.RequireSet2Id, True, EffectiveSet2Pieces(Req));
    Fill(Req.RequireBrandId, False, Max(1, Req.RequireBrandPieces));
    Fill(Req.RequireBrand2Id, False, EffectiveBrand2Pieces(Req));
    for Slot := 0 to 5 do
      if not L.Filled[Slot] then
        PlaceBest(L, Slot, '');
    ConsiderFull(Seeds, SeedN, L);
  end;

  { Certaines synergies demandent de changer deux pièces à la fois. On l'essaie
    sur les meilleurs builds seulement, avec une liste courte par emplacement :
    les mieux notées, plus la meilleure de chaque marque. }
  procedure PairRefine(var P: TPartial);
  const
    TOP = 8;
  var
    Short: array[0..5] of array of Integer;
    Slot, I, K, A, B, X, Y: Integer;
    Brands: string;
    Trial, Base: TLoadout;
    R: Double;
  begin
    CurProbe := P.Probe;
    for Slot := 0 to 5 do
    begin
      SetLength(Short[Slot], 0);
      Brands := '|';
      for I := 0 to High(SlotOrdered[Slot]) do
      begin
        K := SlotOrdered[Slot][I];
        if (I >= TOP) and ((BySlot[Slot][K].BrandId = '') or
           (Pos('|' + BySlot[Slot][K].BrandId + '|', Brands) > 0)) then
          Continue;
        Brands := Brands + BySlot[Slot][K].BrandId + '|';
        SetLength(Short[Slot], Length(Short[Slot]) + 1);
        Short[Slot][High(Short[Slot])] := K;
      end;
    end;
    for A := 0 to 4 do
      for B := A + 1 to 5 do
      begin
        if SlotLocked(Req, A) or SlotLocked(Req, B) then
          Continue;
        Base := P.L;
        Base.Filled[A] := False;
        Base.Slots[A] := EmptyItem;
        Base.Filled[B] := False;
        Base.Slots[B] := EmptyItem;
        for X := 0 to High(Short[A]) do
        begin
          if not CanPlaceGear(Base, BySlot[A][Short[A][X]], A, Req) then
            Continue;
          Trial := Base;
          Trial.Slots[A] := BySlot[A][Short[A][X]];
          Trial.Filled[A] := True;
          for Y := 0 to High(Short[B]) do
          begin
            if not CanPlaceGear(Trial, BySlot[B][Short[B][Y]], B, Req) then
              Continue;
            Trial.Slots[B] := BySlot[B][Short[B][Y]];
            Trial.Filled[B] := True;
            R := RankFull(Trial);
            Trial.Filled[B] := False;
            if R > P.Rank + 0.0001 then
            begin
              P.L := Trial;
              P.L.Filled[B] := True;
              P.Rank := R;
            end;
          end;
        end;
      end;
  end;

  { Remplace les pièces une à une tant que le build progresse. }
  procedure Improve(var P: TPartial; Passes: Integer);
  var
    Pass, S, Slot, I: Integer;
    T: TLoadout;
    R: Double;
    Improved: Boolean;
  begin
    CurProbe := P.Probe;
    P.Rank := RankFull(P.L);
    for Pass := 1 to Passes do
    begin
      Improved := False;
      for S := 0 to 5 do
      begin
        Slot := SLOT_ORDER[S];
        if SlotLocked(Req, Slot) then
          Continue;
        for I := 0 to Counts[Slot] - 1 do
        begin
          T := P.L;
          T.Filled[Slot] := False;
          T.Slots[Slot] := EmptyItem;
          if not CanPlaceGear(T, BySlot[Slot][I], Slot, Req) then
            Continue;
          T.Slots[Slot] := BySlot[Slot][I];
          T.Filled[Slot] := True;
          R := RankFull(T);
          if R > P.Rank + 0.0001 then
          begin
            P.L := T;
            P.Rank := R;
            Improved := True;
          end;
        end;
      end;
      if not Improved then
        Break;
    end;
  end;

  { Chaque arme est évaluée comme arme tenue en main : sinon la secondaire et
    l'arme de poing obtiennent toutes le même score et le choix est arbitraire. }
  function ScoreHeld(const L: TLoadout; const W: TItem): Double;
  var
    T: TLoadout;
  begin
    T := L;
    T.Primary := W;
    T.HasPrimary := True;
    Result := ScoreLoadout(T, Cat, Req, False).Total;
  end;

  { ExoticMode : 0 indifférent, 1 exotique seulement, 2 jamais d'exotique. }
  function PickWeapon(const L: TLoadout; const List: TItemDyn; const Order: array of Integer;
    ExoticMode: Integer; const SkipRef, OnlyClass: string): Integer;
  var
    I, K, Seen: Integer;
    Best, Sc: Double;
  begin
    Result := -1;
    Best := -1E30;
    Seen := 0;
    for I := 0 to High(Order) do
    begin
      if (ExoticMode <> 1) and (Seen >= WEAPON_CANDIDATES) then
        Break;
      K := Order[I];
      if (ExoticMode = 1) and not List[K].IsExotic then
        Continue;
      if (ExoticMode = 2) and List[K].IsExotic then
        Continue;
      if (SkipRef <> '') and (List[K].RefId = SkipRef) then
        Continue;
      if (OnlyClass <> '') and (List[K].WeaponClass <> OnlyClass) then
        Continue;
      Inc(Seen);
      Sc := ScoreHeld(L, List[K]);
      if Sc > Best then
      begin
        Best := Sc;
        Result := K;
      end;
    end;
  end;

  { Choisit une arme en tenant compte de la limite d'un exotique d'arme. }
  function PickSlot(const L: TLoadout; const List: TItemDyn; const Order: array of Integer;
    HaveExotic: Boolean; const SkipRef, OnlyClass: string): Integer;
  begin
    if HaveExotic then
      Exit(PickWeapon(L, List, Order, 2, SkipRef, OnlyClass));
    if Req.RequireExoticWeapon then
    begin
      Result := PickWeapon(L, List, Order, 1, SkipRef, OnlyClass);
      if Result >= 0 then
        Exit;
    end;
    Result := PickWeapon(L, List, Order, 0, SkipRef, OnlyClass);
  end;

  procedure AttachWeapons(var L: TLoadout; const PrimaryClass: string);
  var
    K: Integer;
    HaveExotic: Boolean;
    MainRef: string;
  begin
    L.HasPrimary := False;
    L.HasSecondary := False;
    L.HasSidearm := False;
    HaveExotic := False;
    MainRef := '';

    K := PickSlot(L, Primaries, PrimOrder, False, '', PrimaryClass);
    if (K < 0) and (PrimaryClass <> '') then
      K := PickSlot(L, Primaries, PrimOrder, False, '', '');
    if K >= 0 then
    begin
      L.Primary := Primaries[K];
      L.HasPrimary := True;
      HaveExotic := L.Primary.IsExotic;
      MainRef := L.Primary.RefId;
    end;

    K := PickSlot(L, Seconds, SecOrder, HaveExotic, MainRef, '');
    if K >= 0 then
    begin
      L.Secondary := Seconds[K];
      L.HasSecondary := True;
      HaveExotic := HaveExotic or L.Secondary.IsExotic;
    end;

    K := PickSlot(L, Sides, SideOrder, HaveExotic, '', '');
    if K >= 0 then
    begin
      L.Sidearm := Sides[K];
      L.HasSidearm := True;
    end;
  end;

  function PrimaryIndex(const RefId: string): Integer;
  var
    I: Integer;
  begin
    for I := 0 to High(Primaries) do
      if Primaries[I].RefId = RefId then
        Exit(I);
    Result := -1;
  end;

  procedure SortByWorth(const W: array of Double; var Order: array of Integer);
  var
    I, J, T: Integer;
  begin
    for I := 1 to High(Order) do
    begin
      T := Order[I];
      J := I - 1;
      while (J >= 0) and (W[Order[J]] < W[T]) do
      begin
        Order[J + 1] := Order[J];
        Dec(J);
      end;
      Order[J + 1] := T;
    end;
  end;

  procedure PrepareList(const List: TItemDyn; var Order: array of Integer);
  var
    I: Integer;
    W: array of Double;
  begin
    SetLength(W, Length(List));
    for I := 0 to High(List) do
    begin
      W[I] := CheapWorth(List[I], Cat, Req);
      Order[I] := I;
    end;
    SortByWorth(W, Order);
  end;

  { Répartit le stock entre les neuf positions en écartant ce que la demande refuse. }
  procedure SplitPool;
  var
    I, Slot: Integer;

    procedure Offer(var Arr: TItemDyn; Position: Integer);
    var
      Item: TItem;
    begin
      Item := Pool[I];
      if not AdmitCandidate(Cat, Req, Position, Item) then
        Exit;
      SetLength(Arr, Length(Arr) + 1);
      Arr[High(Arr)] := Item;
    end;

  begin
    for Slot := 0 to 5 do
      SetLength(BySlot[Slot], 0);
    SetLength(Primaries, 0);
    SetLength(Seconds, 0);
    SetLength(Sides, 0);
    for I := 0 to High(Pool) do
      if Pool[I].Kind = 'weapon' then
      begin
        if Pool[I].SlotType = 'sidearm' then
          Offer(Sides, POS_SIDEARM)
        else
        begin
          Offer(Primaries, POS_PRIMARY);
          Offer(Seconds, POS_SECONDARY);
        end;
      end
      else
      begin
        Slot := GearSlotIndex(Pool[I].Slot);
        if Slot >= 0 then
          Offer(BySlot[Slot], Slot);
      end;
    for Slot := 0 to 5 do
      Counts[Slot] := Length(BySlot[Slot]);
  end;

  procedure PrepareWorth;
  var
    S, I: Integer;
  begin
    for S := 0 to 5 do
    begin
      SetLength(SlotWorth[S], Length(BySlot[S]));
      SetLength(SlotOrdered[S], Length(BySlot[S]));
      for I := 0 to High(BySlot[S]) do
      begin
        SlotWorth[S][I] := CheapWorth(BySlot[S][I], Cat, Req);
        SlotOrdered[S][I] := I;
      end;
      SortByWorth(SlotWorth[S], SlotOrdered[S]);
    end;
    SetLength(PrimOrder, Length(Primaries));
    PrepareList(Primaries, PrimOrder);
    SetLength(SecOrder, Length(Seconds));
    PrepareList(Seconds, SecOrder);
    SetLength(SideOrder, Length(Sides));
    PrepareList(Sides, SideOrder);
  end;

  procedure ChooseDefaultProbe;
  var
    I: Integer;
    Best: Double;
  begin
    DefaultProbe := -1;
    Best := -1;
    for I := 0 to High(Primaries) do
      if (not Primaries[I].IsExotic) and (Primaries[I].BaseDamage * Primaries[I].Rpm > Best) then
      begin
        Best := Primaries[I].BaseDamage * Primaries[I].Rpm;
        DefaultProbe := I;
      end;
    if (DefaultProbe < 0) and (Length(Primaries) > 0) then
      DefaultProbe := 0;
    CurProbe := DefaultProbe;
  end;

  { Une armure différente par classe d'arme : bonus de marque et talents liés à
    une arme ne se révèlent qu'avec elle. }
  procedure PlaceWeaponClassSeeds(const Base: TPartial);
  var
    I, K: Integer;
    Done: string;
    P: TPartial;
  begin
    Done := '|';
    for I := 0 to High(PrimOrder) do
    begin
      K := PrimOrder[I];
      if Primaries[K].IsExotic or (Pos('|' + Primaries[K].WeaponClass + '|', Done) > 0) then
        Continue;
      Done := Done + Primaries[K].WeaponClass + '|';
      P := Base;
      P.Probe := K;
      Improve(P, 3);
      if SeedN > High(Seeds) then
        SetLength(Seeds, SeedN + 8);
      Seeds[SeedN] := P;
      Inc(SeedN);
    end;
  end;

  { Arme le build, réajuste l'armure à l'arme retenue, affine, puis contrôle. }
  procedure Finish(const P: TPartial);
  var
    L, Other: TLoadout;
    Q: TPartial;
    Cls, Reason, Skill1, Skill2: string;
    Sc: TScore;
    Talents: array of string;
    I, K: Integer;
  begin
    CurProbe := P.Probe;
    Cls := '';
    if (P.Probe >= 0) and (P.Probe <> DefaultProbe) then
      Cls := Primaries[P.Probe].WeaponClass;
    L := P.L;
    L.Specialization := Req.Specialization;
    ColourCores(Cat, Req, L);
    { L'arme suit l'armure : une marque ou un talent de fusil d'assaut appelle
      un fusil d'assaut, pas la meilleure arme brute. }
    if (Cls = '') and (Req.WeaponClass[0] = '') and (Req.LockedWeaponRef[0] = '') then
      Cls := GearWeaponAffinity(L, Cat);
    AttachWeapons(L, Cls);
    if L.HasPrimary then
    begin
      K := PrimaryIndex(L.Primary.RefId);
      if (K >= 0) and ((P.Probe < 0) or (Primaries[K].WeaponClass <> Primaries[P.Probe].WeaponClass)) then
      begin
        Q := P;
        Q.Probe := K;
        Improve(Q, 2);
        Other := Q.L;
        Other.Specialization := Req.Specialization;
        ColourCores(Cat, Req, Other);
        AttachWeapons(Other, Cls);
        if (ArmorDeficit(Other, Req) <= ArmorDeficit(L, Req)) and
           (TunedValue(Other, Cat, Req) > TunedValue(L, Cat, Req)) then
          L := Other;
      end;
    end;
    TuneBuild(Cat, Req, L);
    if not LoadoutRespects(L, Req) then
      Exit;
    Sc := ScoreLoadout(L, Cat, Req);
    if StatDeficit(Sc, Req) > 0 then
      Exit;

    SetLength(Talents, Length(Sc.ActiveTalents) + 1);
    for I := 0 to High(Sc.ActiveTalents) do
      Talents[I] := Sc.ActiveTalents[I];
    if L.HasPrimary then
      Talents[High(Talents)] := L.Primary.Talent;
    SuggestSkills(Talents, Req.Objective, Sc.SkillTier, Skill1, Skill2, Reason);
    L.Skill1 := Skill1;
    L.Skill2 := Skill2;

    if FinalN > High(Finals) then
      SetLength(Finals, FinalN + 16);
    Finals[FinalN].Loadout := L;
    Finals[FinalN].Score := Sc;
    Finals[FinalN].SkillReason := Reason;
    Inc(FinalN);
  end;

  function Difference(const A, B: TLoadout): Integer;
  var
    I: Integer;
  begin
    Result := 0;
    for I := 0 to 5 do
      if (A.Slots[I].RefId <> B.Slots[I].RefId) or (A.Slots[I].Uid <> B.Slots[I].Uid) then
        Inc(Result);
    if A.Primary.RefId <> B.Primary.RefId then
      Inc(Result);
  end;

  { Du meilleur au moins bon, en sautant les quasi-doublons. Le meilleur build
    de chaque classe d'arme principale passe d'abord, pour ne pas proposer cinq
    variantes autour de la même arme. }
  procedure SelectResults(var Chosen: TOptResultArray);
  var
    I, J, N, MinDiff, Pass: Integer;
    Tmp: TOptResult;
    Distinct: Boolean;
    Taken: array of Boolean;
    Classes: string;

    function ClassKey(const L: TLoadout): string;
    begin
      if L.HasPrimary then
        Result := '|' + L.Primary.WeaponClass + '|'
      else
        Result := '|-|';
    end;

  begin
    for I := 0 to FinalN - 2 do
      for J := I + 1 to FinalN - 1 do
        if Finals[J].Score.Total > Finals[I].Score.Total then
        begin
          Tmp := Finals[I];
          Finals[I] := Finals[J];
          Finals[J] := Tmp;
        end;
    MinDiff := Max(1, Req.MinDifference);
    N := 0;
    SetLength(Chosen, MaxResults);
    SetLength(Taken, FinalN);
    for I := 0 to FinalN - 1 do
      Taken[I] := False;
    Classes := '';
    for Pass := 0 to 1 do
      for I := 0 to FinalN - 1 do
      begin
        if N >= MaxResults then
          Break;
        if Taken[I] then
          Continue;
        if (Pass = 0) and (Pos(ClassKey(Finals[I].Loadout), Classes) > 0) then
          Continue;
        Distinct := True;
        for J := 0 to N - 1 do
          if Difference(Chosen[J].Loadout, Finals[I].Loadout) < MinDiff then
            Distinct := False;
        if Distinct then
        begin
          Chosen[N] := Finals[I];
          Taken[I] := True;
          Classes := Classes + ClassKey(Finals[I].Loadout);
          Inc(N);
        end;
      end;
    SetLength(Chosen, N);
    { remis dans l'ordre du score }
    for I := 0 to N - 2 do
      for J := I + 1 to N - 1 do
        if Chosen[J].Score.Total > Chosen[I].Score.Total then
        begin
          Tmp := Chosen[I];
          Chosen[I] := Chosen[J];
          Chosen[J] := Tmp;
        end;
  end;

begin
  Req := ReqIn;
  ApplyObjectivePreset(Req);
  if MaxResults < 1 then
    MaxResults := 1;
  SetLength(Result, 0);
  SplitPool;
  ChooseDefaultProbe;
  PrepareWorth;

  Note(5, 'Recherche des pièces');
  BeamN := 1;
  SetLength(Beam, 1);
  Beam[0].L := EmptyLoadout;
  Beam[0].Probe := DefaultProbe;
  Beam[0].Rank := RankOf(Beam[0].L);

  for S := 0 to 5 do
  begin
    Slot := SLOT_ORDER[S];
    NextN := 0;
    SetLength(NextBeam, 0);
    if Counts[Slot] = 0 then
    begin
      NextBeam := Beam;
      NextN := BeamN;
    end
    else
      for B := 0 to BeamN - 1 do
      begin
        GearN := Min(Counts[Slot], 18);
        C := 0;
        I := 0;
        while (I < GearN) and (C < BRANCH) do
        begin
          Cand := BySlot[Slot][SlotOrdered[Slot][I]];
          if CanPlaceGear(Beam[B].L, Cand, Slot, Req) then
          begin
            Trial := Beam[B].L;
            Trial.Slots[Slot] := Cand;
            Trial.Filled[Slot] := True;
            Consider(NextBeam, NextN, Trial);
            Inc(C);
          end;
          Inc(I);
        end;
      end;
    KeepBest(NextBeam, NextN, BEAM_WIDTH);
    Beam := NextBeam;
    BeamN := NextN;
    Note(10 + S * 8, 'Emplacement ' + FrSlot(GEAR_SLOT_IDS[Slot]));
  end;

  SeedN := 0;
  SetLength(Seeds, 0);
  for I := 0 to BeamN - 1 do
    ConsiderFull(Seeds, SeedN, Beam[I].L);
  Note(58, 'Ensembles et marques');
  PlaceRequiredGroups;
  for I := 0 to High(Cat.Sets) do
  begin
    if (Req.RequireSetId <> '') and (Cat.Sets[I].Id <> Req.RequireSetId) then
      Continue;
    PlaceSetSeed(Cat.Sets[I].Id);
  end;
  if BeamN > 0 then
  begin
    Trial := Beam[0].L;
    PlaceExoticSeeds(Trial);
    for I := 0 to High(Cat.Brands) do
      PlaceBrandSeed(Trial, Cat.Brands[I].Id);
  end;
  KeepBest(Seeds, SeedN, SEEDS_KEPT);

  Note(68, 'Amélioration locale');
  for B := 0 to SeedN - 1 do
    Improve(Seeds[B], 4);
  KeepBest(Seeds, SeedN, SeedN);
  for B := 0 to Min(2, SeedN) - 1 do
    PairRefine(Seeds[B]);

  Note(78, 'Synergies d''armes');
  if (SeedN > 0) and (Req.WeaponClass[0] = '') and (Req.LockedWeaponRef[0] = '') then
    PlaceWeaponClassSeeds(Seeds[0]);

  Note(86, 'Choix des armes et affinage');
  FinalN := 0;
  SetLength(Finals, 0);
  for B := 0 to SeedN - 1 do
    Finish(Seeds[B]);
  SelectResults(Result);
  Note(100, 'Terminé');
end;

function FindAlternatives(Cat: TCatalog; const Pool: array of TItem; const ReqIn: TBuildRequest;
  const L: TLoadout; Position, Count: Integer): TAlternativeArray;
var
  Req, Freed: TBuildRequest;
  I, J, N, Index: Integer;
  It, Current: TItem;
  T: TLoadout;
  Base: Double;
  Entry: TAlternative;
  HasCurrent: Boolean;

  { Une arme secondaire ou de poing se compare une fois prise en main. }
  function Value(const Build: TLoadout): Double;
  var
    B: TLoadout;
  begin
    B := Build;
    if Position = POS_SECONDARY then
    begin
      B.Primary := Build.Secondary;
      B.HasPrimary := Build.HasSecondary;
    end
    else if Position = POS_SIDEARM then
    begin
      B.Primary := Build.Sidearm;
      B.HasPrimary := Build.HasSidearm;
    end;
    Result := ScoreLoadout(B, Cat, Req, False).Total;
  end;

begin
  SetLength(Result, 0);
  if (Position < 0) or (Position > POS_SIDEARM) then
    Exit;
  Req := ReqIn;
  ApplyObjectivePreset(Req);
  { La position étudiée est libérée : on veut voir ce qu'on pourrait mettre à la place. }
  Freed := Req;
  if Position <= 5 then
  begin
    Freed.LockedRef[Position] := '';
    Freed.LockedUid[Position] := 0;
    Freed.RequiredTalent[Position] := '';
    HasCurrent := L.Filled[Position];
    Current := L.Slots[Position];
  end
  else
  begin
    Freed.LockedWeaponRef[Position - POS_PRIMARY] := '';
    case Position of
      POS_PRIMARY:
      begin
        Freed.RequiredWeaponTalent := '';
        Freed.WeaponClass[0] := '';
        HasCurrent := L.HasPrimary;
        Current := L.Primary;
      end;
      POS_SECONDARY:
      begin
        Freed.WeaponClass[1] := '';
        HasCurrent := L.HasSecondary;
        Current := L.Secondary;
      end;
    else
      HasCurrent := L.HasSidearm;
      Current := L.Sidearm;
    end;
  end;
  Base := Value(L);
  N := 0;
  for I := 0 to High(Pool) do
  begin
    It := Pool[I];
    if Position <= 5 then
    begin
      if (It.Kind = 'weapon') or (GearSlotIndex(It.Slot) <> Position) then
        Continue;
    end
    else if (It.Kind <> 'weapon') or ((Position = POS_SIDEARM) <> (It.SlotType = 'sidearm')) then
      Continue;
    if HasCurrent and (It.RefId = Current.RefId) and (It.Uid = Current.Uid) then
      Continue;
    if not AdmitCandidate(Cat, Freed, Position, It) then
      Continue;
    T := L;
    if Position <= 5 then
    begin
      T.Filled[Position] := False;
      T.Slots[Position] := EmptyItem;
      if not CanPlaceGear(T, It, Position, Freed) then
        Continue;
      T.Slots[Position] := It;
      T.Filled[Position] := True;
    end
    else
    begin
      case Position of
        POS_PRIMARY: T.HasPrimary := False;
        POS_SECONDARY: T.HasSecondary := False;
      else
        T.HasSidearm := False;
      end;
      if It.IsExotic and (ExoticWeaponCount(T) >= 1) then
        Continue;
      if UidUses(T, It.Uid) >= Max(1, It.Quantity) then
        Continue;
      case Position of
        POS_PRIMARY:
        begin
          T.Primary := It;
          T.HasPrimary := True;
        end;
        POS_SECONDARY:
        begin
          T.Secondary := It;
          T.HasSecondary := True;
        end;
      else
        T.Sidearm := It;
        T.HasSidearm := True;
      end;
    end;
    if Position <= POS_PRIMARY then
      TunePosition(Cat, Freed, T, Position);
    if Position <= 5 then
      Entry.Item := T.Slots[Position]
    else if Position = POS_PRIMARY then
      Entry.Item := T.Primary
    else
      Entry.Item := It;
    Entry.Delta := Value(T) - Base;
    Entry.Respects := LoadoutRespects(T, Freed) and
      (StatDeficit(ScoreLoadout(T, Cat, Req, False), Req) <= 0);

    { Insertion triée : les builds conformes d'abord, puis par écart. }
    Index := 0;
    while (Index < N) and not ((Entry.Respects and not Result[Index].Respects) or
          ((Entry.Respects = Result[Index].Respects) and (Entry.Delta > Result[Index].Delta))) do
      Inc(Index);
    SetLength(Result, N + 1);
    for J := N downto Index + 1 do
      Result[J] := Result[J - 1];
    Result[Index] := Entry;
    Inc(N);
  end;
  if (Count > 0) and (N > Count) then
    SetLength(Result, Count);
end;

end.
