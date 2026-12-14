unit uAnalysis;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, uModels, uCatalog, uScoring;

function FindDominated(const Items: array of TItem): TDominanceArray;
function SuggestRecal(const It: TItem; Cat: TCatalog; const Req: TBuildRequest): TRecalHint;

implementation

function RollWorthLocal(const Req: TBuildRequest; const StatId: string; MaxV: Double; IsPercent: Boolean): Double;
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
  else
    Scale := MaxV / 1000;
  Result := Pref * Scale;
end;

function SameRollStats(const A, B: TItem): Boolean;
var
  I, J: Integer;
  Found: Boolean;
begin
  if not SameText(A.Talent, B.Talent) then
    Exit(False);
  if Length(A.Rolls) <> Length(B.Rolls) then
    Exit(False);
  for I := 0 to High(A.Rolls) do
  begin
    Found := False;
    for J := 0 to High(B.Rolls) do
      if (A.Rolls[I].SlotKind = B.Rolls[J].SlotKind) and
         (A.Rolls[I].SlotIndex = B.Rolls[J].SlotIndex) and
         (A.Rolls[I].StatId = B.Rolls[J].StatId) then
        Found := True;
    if not Found then
      Exit(False);
  end;
  Result := True;
end;

function RollValue(const It: TItem; const Kind, StatId: string; Index: Integer): Double;
var
  I: Integer;
begin
  for I := 0 to High(It.Rolls) do
    if (It.Rolls[I].SlotKind = Kind) and (It.Rolls[I].SlotIndex = Index) and
       (It.Rolls[I].StatId = StatId) then
      Exit(It.Rolls[I].Value);
  Result := 0;
end;

function IsStrictlyWorse(const A, B: TItem): Boolean;
var
  I: Integer;
  Worse: Boolean;
  BV: Double;
begin
  Result := False;
  if (A.Uid = B.Uid) or (A.RefId = '') or (A.RefId <> B.RefId) then
    Exit;
  if not SameRollStats(A, B) then
    Exit;
  Worse := False;
  for I := 0 to High(A.Rolls) do
  begin
    BV := RollValue(B, A.Rolls[I].SlotKind, A.Rolls[I].StatId, A.Rolls[I].SlotIndex);
    if A.Rolls[I].Value > BV + 0.0001 then
      Exit(False);
    if A.Rolls[I].Value < BV - 0.0001 then
      Worse := True;
  end;
  Result := Worse;
end;

function FindDominated(const Items: array of TItem): TDominanceArray;
var
  I, J, N: Integer;
begin
  N := 0;
  SetLength(Result, 0);
  for I := 0 to High(Items) do
    for J := 0 to High(Items) do
      if IsStrictlyWorse(Items[I], Items[J]) then
      begin
        SetLength(Result, N + 1);
        Result[N].WorseUid := Items[I].Uid;
        Result[N].BetterUid := Items[J].Uid;
        Result[N].Reason := 'Mêmes attributs, toutes les valeurs sont inférieures ou égales.';
        Inc(N);
      end;
end;

function SpecFor(const It: TItem; const Kind: string; Index: Integer): string;
var
  I: Integer;
begin
  for I := 0 to High(It.Specs) do
    if (It.Specs[I].Kind = Kind) and (It.Specs[I].Index = Index) then
      Exit(It.Specs[I].Spec);
  Result := '';
end;

function SuggestRecal(const It: TItem; Cat: TCatalog; const Req: TBuildRequest): TRecalHint;
var
  I, J: Integer;
  Local: TBuildRequest;
  WorstI: Integer;
  WorstEff, Eff, BestWorth, Worth: Double;
  Mode, Ident, Excl: string;
  HasValue, Pct: Boolean;
  Value: Double;
  Attr: TAttributeInfo;
  List: array of TAttributeInfo;
  Used: Boolean;
begin
  Result := Default(TRecalHint);
  if Cat = nil then
    Exit;
  if It.IsExotic then
  begin
    Result.Note := 'Les objets exotiques ne se recalibrent pas.';
    Exit;
  end;
  Local := Req;
  ApplyObjectivePreset(Local);
  WorstI := -1;
  WorstEff := 1E30;
  for I := 0 to High(It.Rolls) do
    if (It.Rolls[I].SlotKind = 'core') or (It.Rolls[I].SlotKind = 'minor') then
    begin
      Attr := Cat.AttributeById(It.Rolls[I].AttributeId);
      if Attr.RangeMax <= 0 then
        Continue;
      Eff := (It.Rolls[I].Value / Attr.RangeMax) * StatPreference(Local, It.Rolls[I].StatId);
      if Eff < WorstEff then
      begin
        WorstEff := Eff;
        WorstI := I;
      end;
    end;
  if WorstI < 0 then
  begin
    Result.Note := 'Aucun attribut recalibrable.';
    Exit;
  end;
  ParseSlotSpec(SpecFor(It, It.Rolls[WorstI].SlotKind, It.Rolls[WorstI].SlotIndex),
    Mode, Ident, HasValue, Value, Pct, Excl);
  if Mode = 'fixed' then
  begin
    Result.Note := 'Cet attribut est fixe sur la pièce de référence.';
    Exit;
  end;
  if Mode <> 'type' then
  begin
    Result.Note := 'Emplacement non recalibrable.';
    Exit;
  end;
  List := Cat.AttributesMatching(Ident, Excl);
  BestWorth := RollWorthLocal(Local, It.Rolls[WorstI].StatId, It.Rolls[WorstI].Value, It.Rolls[WorstI].IsPercent);
  Attr := Default(TAttributeInfo);
  for I := 0 to High(List) do
  begin
    Used := False;
    for J := 0 to High(It.Rolls) do
      if (J <> WorstI) and (It.Rolls[J].StatId = List[I].StatId) then
        Used := True;
    if Used then
      Continue;
    Worth := RollWorthLocal(Local, List[I].StatId, List[I].RangeMax, List[I].IsPercent);
    if Worth > BestWorth then
    begin
      BestWorth := Worth;
      Attr := List[I];
    end;
  end;
  if Attr.Id = '' then
  begin
    Result.Note := 'Le jet actuel est déjà le plus utile pour cet objectif.';
    Exit;
  end;
  Result.HasHint := True;
  Result.SlotKind := It.Rolls[WorstI].SlotKind;
  Result.SlotIndex := It.Rolls[WorstI].SlotIndex;
  Result.FromAttribute := It.Rolls[WorstI].AttributeId;
  Result.FromStat := It.Rolls[WorstI].StatId;
  Result.ToAttribute := Attr.Id;
  Result.ToStat := Attr.StatId;
  Result.ToValue := Attr.RangeMax;
  Result.ToIsPercent := Attr.IsPercent;
  Result.Note := 'Recalibrer ' + Cat.StatCaption(Result.FromStat) + ' vers ' +
    Cat.StatCaption(Result.ToStat) + ' au maximum (' + FormatFloat('0.##', Result.ToValue) + ').';
end;

end.
