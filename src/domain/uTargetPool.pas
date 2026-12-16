unit uTargetPool;

{ Base complète (cible) : chaque pièce de référence avec les meilleurs attributs,
  mods et talents pour l'objectif demandé. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, uModels, uCatalog, uScoring;

function RollWorth(const Req: TBuildRequest; const StatId: string; MaxV: Double; IsPercent: Boolean): Double;
function BuildTargetPool(Cat: TCatalog; const Req: TBuildRequest): TItemArray;
{ Complète un build de référence (builds méta) : chaque pièce sans attributs
  reçoit les meilleurs jets pour l'objectif, et le talent prévu si aucun n'est
  imposé. Les pièces de l'inventaire (Uid > 0) ne sont pas touchées. }
procedure FillTargetRolls(var L: TLoadout; Cat: TCatalog; const Req: TBuildRequest);

implementation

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

procedure FillTargetRolls(var L: TLoadout; Cat: TCatalog; const Req: TBuildRequest);
var
  Local: TBuildRequest;
  I: Integer;

  procedure Fill(var It: TItem);
  var
    God: TItem;
  begin
    if (It.Uid > 0) or (Length(It.Rolls) > 0) or (It.RefId = '') then
      Exit;
    God := MakeGodRoll(It, Cat, Local, It.Uid);
    It.Rolls := God.Rolls;
    if It.Talent = '' then
      It.Talent := God.Talent;
  end;

begin
  if Cat = nil then
    Exit;
  Local := Req;
  ApplyObjectivePreset(Local);
  for I := 0 to 5 do
    if L.Filled[I] then
      Fill(L.Slots[I]);
  if L.HasPrimary then
    Fill(L.Primary);
  if L.HasSecondary then
    Fill(L.Secondary);
  if L.HasSidearm then
    Fill(L.Sidearm);
end;

end.
