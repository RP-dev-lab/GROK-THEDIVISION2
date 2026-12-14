unit uOptimizer;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, uModels, uCatalog, uScoring;

type
  TOptProgress = procedure(Pct: Integer; const Msg: string) of object;

  TOptResult = record
    Loadout: TLoadout;
    Score: TScore;
  end;
  TOptResultArray = array of TOptResult;

function BuildTargetPool(Cat: TCatalog; const Req: TBuildRequest): TItemArray;
function Optimize(Cat: TCatalog; const Pool: array of TItem; const ReqIn: TBuildRequest;
  MaxResults: Integer; Progress: TOptProgress): TOptResultArray;
function LoadoutRespects(const L: TLoadout; const Req: TBuildRequest): Boolean;

implementation

uses
  Math;

procedure CountCoresPublic(const L: TLoadout; out RedN, BlueN, YellowN: Integer); forward;

function RollWorth(const Req: TBuildRequest; const StatId: string; MaxV: Double; IsPercent: Boolean): Double;
var
  Pref, Scale: Double;
begin
  Pref := StatPreference(Req, StatId);
  if IsPercent then
    Scale := MaxV
  else if StatId = 'armor' then
    Scale := (MaxV / 170000) * 15
  else if StatId = 'skill-tier' then
    Scale := MaxV * 15
  else if StatId = 'armor-regeneration' then
    Scale := (MaxV / 5000) * 8
  else
    Scale := MaxV / 1000;
  Result := Pref * Scale;
end;

function BestAttribute(Cat: TCatalog; const Req: TBuildRequest; const Slug, Exclusions: string;
  const UsedStats: array of string): TAttributeInfo;
var
  List: array of TAttributeInfo;
  I, J: Integer;
  Best, Worth: Double;
  Used: Boolean;
begin
  Result := Default(TAttributeInfo);
  List := Cat.AttributesMatching(Slug, Exclusions);
  Best := -1;
  for I := 0 to High(List) do
  begin
    Used := False;
    for J := 0 to High(UsedStats) do
      if UsedStats[J] = List[I].StatId then
        Used := True;
    if Used then
      Continue;
    Worth := RollWorth(Req, List[I].StatId, List[I].RangeMax, List[I].IsPercent);
    if Worth > Best then
    begin
      Best := Worth;
      Result := List[I];
    end;
  end;
end;

function BestTalent(Cat: TCatalog; const Req: TBuildRequest; const Kind, Token: string): string;
var
  I: Integer;
  Power, Best: Double;
begin
  Result := '';
  Best := 0;
  for I := 0 to High(Cat.Talents) do
    if SameText(Cat.Talents[I].Kind, Kind) and HasToken(Cat.Talents[I].Compatibility, Token) then
    begin
      Power := TalentObjectivePower(Cat, Cat.Talents[I].Name, Req);
      if Power > Best then
      begin
        Best := Power;
        Result := Cat.Talents[I].Name;
      end;
    end;
end;

function MakeGodRoll(const Template: TItem; Cat: TCatalog; const Req: TBuildRequest; Uid: Integer): TItem;
var
  S, N, U: Integer;
  Mode, Ident, Excl: string;
  HasValue, Pct: Boolean;
  Value: Double;
  Attr: TAttributeInfo;
  Used: array of string;
  ModI, BestMod: Integer;
  BestW, W: Double;
begin
  Result := Template;
  Result.Uid := Uid;
  Result.Quantity := 1;
  SetLength(Result.Rolls, 0);
  SetLength(Used, 0);
  U := 0;
  for S := 0 to High(Template.Specs) do
  begin
    ParseSlotSpec(Template.Specs[S].Spec, Mode, Ident, HasValue, Value, Pct, Excl);
    if Template.Specs[S].Kind = 'talent' then
    begin
      if Mode = 'fixed' then
        Result.Talent := Ident
      else if Mode = 'type' then
      begin
        if Result.Kind = 'weapon' then
          Result.Talent := BestTalent(Cat, Req, 'weapon', Ident)
        else
          Result.Talent := BestTalent(Cat, Req, 'gear', Ident);
      end;
    end
    else if (Template.Specs[S].Kind = 'core') or (Template.Specs[S].Kind = 'minor') then
    begin
      if Mode = 'fixed' then
      begin
        Attr := Cat.AttributeById(Ident);
        if Attr.Id = '' then
          Continue;
        if not HasValue then
        begin
          Value := Attr.RangeMax;
          Pct := Attr.IsPercent;
        end;
      end
      else if Mode = 'type' then
      begin
        Attr := BestAttribute(Cat, Req, Ident, Excl, Used);
        if Attr.Id = '' then
          Continue;
        Value := Attr.RangeMax;
        Pct := Attr.IsPercent;
      end
      else
        Continue;
      N := Length(Result.Rolls);
      SetLength(Result.Rolls, N + 1);
      Result.Rolls[N].SlotKind := Template.Specs[S].Kind;
      Result.Rolls[N].SlotIndex := Template.Specs[S].Index;
      Result.Rolls[N].AttributeId := Attr.Id;
      Result.Rolls[N].StatId := Attr.StatId;
      Result.Rolls[N].Value := Value;
      Result.Rolls[N].IsPercent := Pct;
      SetLength(Used, U + 1);
      Used[U] := Attr.StatId;
      Inc(U);
    end
    else if (Template.Specs[S].Kind = 'mod') and (Mode = 'type') then
    begin
      BestMod := -1;
      BestW := 0;
      for ModI := 0 to High(Cat.GearMods) do
      begin
        W := RollWorth(Req, Cat.GearMods[ModI].StatId, Cat.GearMods[ModI].RangeMax, Cat.GearMods[ModI].IsPercent);
        if W > BestW then
        begin
          BestW := W;
          BestMod := ModI;
        end;
      end;
      if BestMod >= 0 then
      begin
        N := Length(Result.Rolls);
        SetLength(Result.Rolls, N + 1);
        Result.Rolls[N].SlotKind := 'mod';
        Result.Rolls[N].SlotIndex := Template.Specs[S].Index;
        Result.Rolls[N].AttributeId := Cat.GearMods[BestMod].Id;
        Result.Rolls[N].StatId := Cat.GearMods[BestMod].StatId;
        Result.Rolls[N].Value := Cat.GearMods[BestMod].RangeMax;
        Result.Rolls[N].IsPercent := Cat.GearMods[BestMod].IsPercent;
      end;
    end;
  end;
end;

function BuildTargetPool(Cat: TCatalog; const Req: TBuildRequest): TItemArray;
var
  I, N: Integer;
  Local: TBuildRequest;
begin
  Local := Req;
  ApplyObjectivePreset(Local);
  N := 0;
  SetLength(Result, Length(Cat.Gear) + Length(Cat.Weapons));
  for I := 0 to High(Cat.Gear) do
  begin
    Result[N] := MakeGodRoll(Cat.Gear[I], Cat, Local, -(N + 1));
    Inc(N);
  end;
  for I := 0 to High(Cat.Weapons) do
  begin
    Result[N] := MakeGodRoll(Cat.Weapons[I], Cat, Local, -(N + 1));
    if (not Result[N].IsExotic) and (Result[N].SlotType = 'main') then
      Result[N].Quantity := 2;
    Inc(N);
  end;
  SetLength(Result, N);
end;

function ExoticGearCount(const L: TLoadout): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to 5 do
    if L.Filled[I] and L.Slots[I].IsExotic then
      Inc(Result);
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

function LoadoutRespects(const L: TLoadout; const Req: TBuildRequest): Boolean;
var
  I, ExGear, ExWeap,   RedN, BlueN, YellowN: Integer;
begin
  ExGear := ExoticGearCount(L);
  ExWeap := 0;
  if L.HasPrimary and L.Primary.IsExotic then
    Inc(ExWeap);
  if L.HasSecondary and L.Secondary.IsExotic then
    Inc(ExWeap);
  if L.HasSidearm and L.Sidearm.IsExotic then
    Inc(ExWeap);
  if (ExGear > 1) or (ExWeap > 1) then
    Exit(False);
  if Req.RequireExoticGear and (ExGear < 1) then
    Exit(False);
  if Req.RequireExoticWeapon and (ExWeap < 1) then
    Exit(False);
  if (Req.RequireSetId <> '') and (PieceCount(L, Req.RequireSetId, True) < 4) then
    Exit(False);
  if (Req.RequireBrandId <> '') and
     (PieceCount(L, Req.RequireBrandId, False) < Max(1, Req.RequireBrandPieces)) then
    Exit(False);
  CountCoresPublic(L, RedN, BlueN, YellowN);
  if (Req.MinRed > 0) and (RedN < Req.MinRed) then
    Exit(False);
  if (Req.MinBlue > 0) and (BlueN < Req.MinBlue) then
    Exit(False);
  if (Req.MinYellow > 0) and (YellowN < Req.MinYellow) then
    Exit(False);
  for I := 0 to 5 do
    if SlotLocked(Req, I) then
    begin
      if not L.Filled[I] then
        Exit(False);
      if not MatchesLock(Req, I, L.Slots[I]) then
        Exit(False);
    end;
  Result := True;
end;

procedure CountCoresPublic(const L: TLoadout; out RedN, BlueN, YellowN: Integer);
var
  I, R: Integer;
begin
  RedN := 0;
  BlueN := 0;
  YellowN := 0;
  for I := 0 to 5 do
    if L.Filled[I] then
      for R := 0 to High(L.Slots[I].Rolls) do
        if L.Slots[I].Rolls[R].SlotKind = 'core' then
        begin
          if L.Slots[I].Rolls[R].StatId = 'weapon-damage' then
            Inc(RedN)
          else if L.Slots[I].Rolls[R].StatId = 'armor' then
            Inc(BlueN)
          else if L.Slots[I].Rolls[R].StatId = 'skill-tier' then
            Inc(YellowN);
        end;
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
  end;
  TPartialDyn = array of TPartial;
  TItemDyn = array of TItem;

function Optimize(Cat: TCatalog; const Pool: array of TItem; const ReqIn: TBuildRequest;
  MaxResults: Integer; Progress: TOptProgress): TOptResultArray;

const
  BEAM_WIDTH = 22;
  BRANCH = 6;
  SLOT_ORDER: array[0..5] of Integer = (1, 2, 0, 4, 3, 5);

var
  Req: TBuildRequest;
  BySlot: array[0..5] of TItemDyn;
  Mains, Sides: TItemDyn;
  Probe: TItem;
  HasProbe: Boolean;
  Beam, NextBeam, Seeds: TPartialDyn;
  BeamN, NextN, SeedN: Integer;
  I, S, Slot, B, C, Pass, GearN, MainN, SideN: Integer;
  Counts: array[0..5] of Integer;
  L: TLoadout;
  Worth: array of Double;
  Idx: array of Integer;
  TmpI: Integer;
  TmpD: Double;
  Cand: TItem;
  Trial: TLoadout;
  Finals: array of TOptResult;
  FinalN, R, K: Integer;
  TmpRes: TOptResult;
  Sig: string;
  SeenSig: array of string;
  Dup: Boolean;

  procedure Note(Pct: Integer; const Msg: string);
  begin
    if Assigned(Progress) then
      Progress(Pct, Msg);
  end;

  procedure PushItem(var Arr: TItemDyn; var Count: Integer; const It: TItem);
  begin
    if Count > High(Arr) then
      SetLength(Arr, Count + 8);
    Arr[Count] := It;
    Inc(Count);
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

  function RankOf(const L: TLoadout): Double;
  var
    T: TLoadout;
    S: TScore;
  begin
    T := L;
    if HasProbe and not T.HasPrimary then
    begin
      T.Primary := Probe;
      T.HasPrimary := True;
    end;
    S := ScoreLoadout(T, Cat, Req);
    Result := S.Total + Lookahead(L);
  end;

  procedure Consider(var Dest: TPartialDyn; var DestN: Integer; const L: TLoadout);
  var
    P: TPartial;
  begin
    if DestN > High(Dest) then
      SetLength(Dest, DestN + 16);
    P.L := L;
    P.Rank := RankOf(L);
    Dest[DestN] := P;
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

  procedure PlaceSeed(const SetId: string);
  var
    L: TLoadout;
    Slot, I, Placed, BestI: Integer;
    Best: Double;
    Chosen: array[0..5] of Boolean;
  begin
    L := EmptyLoadout;
    Placed := 0;
    for Slot := 0 to 5 do
      Chosen[Slot] := False;
    { Prefer chest and backpack of the set, then any slot, until 4 pieces. }
    for Slot := 0 to 5 do
    begin
      if Placed >= 4 then
        Break;
      Best := -1E30;
      BestI := -1;
      for I := 0 to High(BySlot[Slot]) do
        if (BySlot[Slot][I].SetId = SetId) and CanPlaceGear(L, BySlot[Slot][I], Slot, Req) then
          if CheapWorth(BySlot[Slot][I], Cat, Req) > Best then
          begin
            Best := CheapWorth(BySlot[Slot][I], Cat, Req);
            BestI := I;
          end;
      if BestI >= 0 then
      begin
        L.Slots[Slot] := BySlot[Slot][BestI];
        L.Filled[Slot] := True;
        Chosen[Slot] := True;
        Inc(Placed);
      end;
    end;
    if Placed < 4 then
      Exit;
    for Slot := 0 to 5 do
      if not L.Filled[Slot] then
      begin
        Best := -1E30;
        BestI := -1;
        for I := 0 to High(BySlot[Slot]) do
          if CanPlaceGear(L, BySlot[Slot][I], Slot, Req) and
             (CheapWorth(BySlot[Slot][I], Cat, Req) > Best) then
          begin
            Best := CheapWorth(BySlot[Slot][I], Cat, Req);
            BestI := I;
          end;
        if BestI >= 0 then
        begin
          L.Slots[Slot] := BySlot[Slot][BestI];
          L.Filled[Slot] := True;
        end;
      end;
    Consider(Seeds, SeedN, L);
  end;

  procedure AttachWeapons(var L: TLoadout);
  var
    I, N, Limit: Integer;
    Order: array of Integer;
    Tmp: Integer;
    BestP, BestS, BestSide: Integer;
    BestScore, Sc: Double;
    Trial: TLoadout;
    S: TScore;
  begin
    L.HasPrimary := False;
    L.HasSecondary := False;
    L.HasSidearm := False;
    N := Length(Mains);
    SetLength(Order, N);
    for I := 0 to N - 1 do
      Order[I] := I;
    for I := 0 to N - 2 do
      for Limit := I + 1 to N - 1 do
        if CheapWorth(Mains[Order[Limit]], Cat, Req) > CheapWorth(Mains[Order[I]], Cat, Req) then
        begin
          Tmp := Order[I];
          Order[I] := Order[Limit];
          Order[Limit] := Tmp;
        end;
    if N > 24 then
      N := 24;
    BestP := -1;
    BestScore := -1E30;
    for I := 0 to N - 1 do
    begin
      Trial := L;
      Trial.Primary := Mains[Order[I]];
      Trial.HasPrimary := True;
      S := ScoreLoadout(Trial, Cat, Req);
      Sc := S.Total;
      if Sc > BestScore then
      begin
        BestScore := Sc;
        BestP := Order[I];
      end;
    end;
    if BestP >= 0 then
    begin
      L.Primary := Mains[BestP];
      L.HasPrimary := True;
    end;
    BestS := -1;
    BestScore := -1E30;
    for I := 0 to N - 1 do
    begin
      if L.HasPrimary and (Mains[Order[I]].Uid = L.Primary.Uid) and
         (UidUses(L, Mains[Order[I]].Uid) >= Max(1, Mains[Order[I]].Quantity)) then
        Continue;
      if L.HasPrimary and L.Primary.IsExotic and Mains[Order[I]].IsExotic then
        Continue;
      Trial := L;
      Trial.Secondary := Mains[Order[I]];
      Trial.HasSecondary := True;
      S := ScoreLoadout(Trial, Cat, Req);
      if S.Total > BestScore then
      begin
        BestScore := S.Total;
        BestS := Order[I];
      end;
    end;
    if BestS >= 0 then
    begin
      L.Secondary := Mains[BestS];
      L.HasSecondary := True;
    end;
    BestSide := -1;
    BestScore := -1E30;
    for I := 0 to High(Sides) do
    begin
      if L.HasPrimary and L.Primary.IsExotic and Sides[I].IsExotic then
        Continue;
      if L.HasSecondary and L.Secondary.IsExotic and Sides[I].IsExotic then
        Continue;
      Trial := L;
      Trial.Sidearm := Sides[I];
      Trial.HasSidearm := True;
      S := ScoreLoadout(Trial, Cat, Req);
      if S.Total > BestScore then
      begin
        BestScore := S.Total;
        BestSide := I;
      end;
    end;
    if BestSide >= 0 then
    begin
      L.Sidearm := Sides[BestSide];
      L.HasSidearm := True;
    end;
  end;

begin
  Req := ReqIn;
  ApplyObjectivePreset(Req);
  if MaxResults < 1 then
    MaxResults := 1;
  SetLength(Result, 0);
  for S := 0 to 5 do
  begin
    Counts[S] := 0;
    SetLength(BySlot[S], 0);
  end;
  MainN := 0;
  SideN := 0;
  SetLength(Mains, 0);
  SetLength(Sides, 0);
  for I := 0 to High(Pool) do
    if Pool[I].Kind = 'weapon' then
    begin
      if Pool[I].SlotType = 'sidearm' then
        PushItem(Sides, SideN, Pool[I])
      else
        PushItem(Mains, MainN, Pool[I]);
    end
    else
    begin
      Slot := GearSlotIndex(Pool[I].Slot);
      if Slot >= 0 then
        PushItem(BySlot[Slot], Counts[Slot], Pool[I]);
    end;
  SetLength(Mains, MainN);
  SetLength(Sides, SideN);
  for S := 0 to 5 do
    SetLength(BySlot[S], Counts[S]);

  HasProbe := False;
  Probe := EmptyItem;
  TmpD := -1;
  for I := 0 to High(Mains) do
    if (not Mains[I].IsExotic) and (Mains[I].BaseDamage * Mains[I].Rpm > TmpD) then
    begin
      TmpD := Mains[I].BaseDamage * Mains[I].Rpm;
      Probe := Mains[I];
      HasProbe := True;
    end;
  if not HasProbe and (Length(Mains) > 0) then
  begin
    Probe := Mains[0];
    HasProbe := True;
  end;

  Note(5, 'Recherche des pièces');
  BeamN := 1;
  SetLength(Beam, 1);
  Beam[0].L := EmptyLoadout;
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
        GearN := Counts[Slot];
        SetLength(Worth, GearN);
        SetLength(Idx, GearN);
        for I := 0 to GearN - 1 do
        begin
          Idx[I] := I;
          Worth[I] := CheapWorth(BySlot[Slot][I], Cat, Req);
        end;
        for I := 0 to GearN - 2 do
          for C := I + 1 to GearN - 1 do
            if Worth[Idx[C]] > Worth[Idx[I]] then
            begin
              TmpI := Idx[I];
              Idx[I] := Idx[C];
              Idx[C] := TmpI;
            end;
        if GearN > 18 then
          GearN := 18;
        C := 0;
        I := 0;
        while (I < GearN) and (C < BRANCH) do
        begin
          Cand := BySlot[Slot][Idx[I]];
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
        if SlotLocked(Req, Slot) then
          for I := 0 to Counts[Slot] - 1 do
            if MatchesLock(Req, Slot, BySlot[Slot][I]) and CanPlaceGear(Beam[B].L, BySlot[Slot][I], Slot, Req) then
            begin
              Trial := Beam[B].L;
              Trial.Slots[Slot] := BySlot[Slot][I];
              Trial.Filled[Slot] := True;
              Consider(NextBeam, NextN, Trial);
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
    Consider(Seeds, SeedN, Beam[I].L);
  Note(60, 'Ensembles et marques');
  for I := 0 to High(Cat.Sets) do
  begin
    if (Req.RequireSetId <> '') and (Cat.Sets[I].Id <> Req.RequireSetId) then
      Continue;
    PlaceSeed(Cat.Sets[I].Id);
  end;
  KeepBest(Seeds, SeedN, 16);

  Note(75, 'Amélioration locale');
  for B := 0 to SeedN - 1 do
    for Pass := 1 to 2 do
      for S := 0 to 5 do
      begin
        Slot := SLOT_ORDER[S];
        if SlotLocked(Req, Slot) then
          Continue;
        for I := 0 to Counts[Slot] - 1 do
        begin
          Cand := BySlot[Slot][I];
          Trial := Seeds[B].L;
          Trial.Filled[Slot] := False;
          Trial.Slots[Slot] := EmptyItem;
          if not CanPlaceGear(Trial, Cand, Slot, Req) then
            Continue;
          Trial.Slots[Slot] := Cand;
          Trial.Filled[Slot] := True;
          TmpD := RankOf(Trial);
          if TmpD > Seeds[B].Rank + 0.0001 then
          begin
            Seeds[B].L := Trial;
            Seeds[B].Rank := TmpD;
          end;
        end;
      end;

  Note(88, 'Choix des armes');
  FinalN := 0;
  SetLength(Finals, 0);
  SetLength(SeenSig, 0);
  for B := 0 to SeedN - 1 do
  begin
    L := Seeds[B].L;
    L.Specialization := Req.Specialization;
    AttachWeapons(L);
    if not LoadoutRespects(L, Req) then
      Continue;
    Sig := '';
    for S := 0 to 5 do
      if L.Filled[S] then
        Sig := Sig + L.Slots[S].RefId + '/' + IntToStr(L.Slots[S].Uid) + '|';
    if L.HasPrimary then
      Sig := Sig + 'P' + L.Primary.RefId;
    Dup := False;
    for K := 0 to High(SeenSig) do
      if SeenSig[K] = Sig then
        Dup := True;
    if Dup then
      Continue;
    SetLength(SeenSig, Length(SeenSig) + 1);
    SeenSig[High(SeenSig)] := Sig;
    if FinalN > High(Finals) then
      SetLength(Finals, FinalN + 8);
    Finals[FinalN].Loadout := L;
    Finals[FinalN].Score := ScoreLoadout(L, Cat, Req);
    Inc(FinalN);
  end;

  for I := 0 to FinalN - 2 do
    for R := I + 1 to FinalN - 1 do
      if Finals[R].Score.Total > Finals[I].Score.Total then
      begin
        TmpRes := Finals[I];
        Finals[I] := Finals[R];
        Finals[R] := TmpRes;
      end;

  if FinalN > MaxResults then
    FinalN := MaxResults;
  SetLength(Result, FinalN);
  for I := 0 to FinalN - 1 do
    Result[I] := Finals[I];
  Note(100, 'Terminé');
end;

end.
