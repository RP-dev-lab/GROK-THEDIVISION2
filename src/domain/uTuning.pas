unit uTuning;

{ Builds « base complète » : les attributs et talents libres sont d'abord choisis
  avec des poids fixes. On les réajuste ici selon le score réel, car leur valeur
  dépend du reste du build (chance et dégâts critiques se multiplient, un talent
  demande une arme précise…). Les pièces possédées (Uid > 0) ne changent jamais. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, uModels, uCatalog, uScoring, uConstraints;

{ Score du build, moins une lourde pénalité par valeur minimale non atteinte. }
function TunedValue(const L: TLoadout; Cat: TCatalog; const Req: TBuildRequest): Double;
procedure TuneBuild(Cat: TCatalog; const Req: TBuildRequest; var L: TLoadout);
{ Recolore des cœurs libres jusqu'à atteindre les couleurs exigées. }
procedure ColourCores(Cat: TCatalog; const Req: TBuildRequest; var L: TLoadout);
{ N'affine qu'une position (0 à 5 = armure, 6 = arme principale). }
procedure TunePosition(Cat: TCatalog; const Req: TBuildRequest; var L: TLoadout; Position: Integer);

implementation

function TunedValue(const L: TLoadout; Cat: TCatalog; const Req: TBuildRequest): Double;
var
  Sc: TScore;
begin
  Sc := ScoreLoadout(L, Cat, Req, False);
  Result := Sc.Total - 1E6 * (StatDeficit(Sc, Req) + ArmorDeficit(L, Req));
end;

function SpecText(const It: TItem; const Kind: string; Index: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(It.Specs) do
    if (It.Specs[I].Kind = Kind) and (It.Specs[I].Index = Index) then
      Exit(It.Specs[I].Spec);
end;

{ Essaie chaque talent compatible avec l'emplacement libre et garde le meilleur. }
function TuneTalent(Cat: TCatalog; const Req: TBuildRequest; var L: TLoadout; var It: TItem): Boolean;
var
  S, T: Integer;
  Mode, Ident, Excl, Kind, Chosen: string;
  HasValue, Pct: Boolean;
  Value, Best, Sc: Double;
begin
  Result := False;
  if It.Uid >= 0 then
    Exit;
  for S := 0 to High(It.Specs) do
  begin
    if It.Specs[S].Kind <> 'talent' then
      Continue;
    ParseSlotSpec(It.Specs[S].Spec, Mode, Ident, HasValue, Value, Pct, Excl);
    if Mode <> 'type' then
      Continue;
    if It.Kind = 'weapon' then
      Kind := 'weapon'
    else
      Kind := 'gear';
    Chosen := It.Talent;
    Best := TunedValue(L, Cat, Req);
    for T := 0 to High(Cat.Talents) do
      if SameText(Cat.Talents[T].Kind, Kind) and HasToken(Cat.Talents[T].Compatibility, Ident) then
      begin
        It.Talent := Cat.Talents[T].Name;
        Sc := TunedValue(L, Cat, Req);
        if Sc > Best + 0.0001 then
        begin
          Best := Sc;
          Chosen := It.Talent;
          Result := True;
        end;
      end;
    It.Talent := Chosen;
  end;
end;

function TuneRolls(Cat: TCatalog; const Req: TBuildRequest; var L: TLoadout; var It: TItem): Boolean;
var
  R, J, K: Integer;
  Mode, Ident, Excl: string;
  HasValue, Pct, Used: Boolean;
  Value, Best: Double;
  Attrs: TAttributeArray;
  Original, Chosen, Candidate: TRoll;

  procedure TryRoll;
  var
    Sc: Double;
  begin
    It.Rolls[R] := Candidate;
    Sc := TunedValue(L, Cat, Req);
    if Sc > Best + 0.0001 then
    begin
      Best := Sc;
      Chosen := Candidate;
      Result := True;
    end;
  end;

begin
  Result := False;
  if It.Uid >= 0 then
    Exit;
  { La copie est partagée avec la liste des candidats tant qu'on ne la détache pas. }
  SetLength(It.Rolls, Length(It.Rolls));
  Best := TunedValue(L, Cat, Req);
  for R := 0 to High(It.Rolls) do
  begin
    { La couleur d'un cœur libre se choisit aussi : elle change tout l'équilibre. }
    if (It.Rolls[R].SlotKind <> 'core') and (It.Rolls[R].SlotKind <> 'minor') and
       (It.Rolls[R].SlotKind <> 'mod') then
      Continue;
    ParseSlotSpec(SpecText(It, It.Rolls[R].SlotKind, It.Rolls[R].SlotIndex),
      Mode, Ident, HasValue, Value, Pct, Excl);
    if Mode <> 'type' then
      Continue;
    Original := It.Rolls[R];
    Chosen := Original;
    Candidate := Original;
    if Original.SlotKind = 'mod' then
      for J := 0 to High(Cat.GearMods) do
      begin
        Candidate.AttributeId := Cat.GearMods[J].Id;
        Candidate.StatId := Cat.GearMods[J].StatId;
        Candidate.Value := Cat.GearMods[J].RangeMax;
        Candidate.IsPercent := Cat.GearMods[J].IsPercent;
        TryRoll;
      end
    else
    begin
      Attrs := Cat.AttributesMatching(Ident, Excl);
      for J := 0 to High(Attrs) do
      begin
        Used := False;
        for K := 0 to High(It.Rolls) do
          if (K <> R) and (It.Rolls[K].SlotKind <> 'mod') and (It.Rolls[K].StatId = Attrs[J].StatId) then
            Used := True;
        if Used then
          Continue;
        Candidate.AttributeId := Attrs[J].Id;
        Candidate.StatId := Attrs[J].StatId;
        Candidate.Value := Attrs[J].RangeMax;
        Candidate.IsPercent := Attrs[J].IsPercent;
        TryRoll;
      end;
    end;
    It.Rolls[R] := Chosen;
  end;
end;

procedure ColourCores(Cat: TCatalog; const Req: TBuildRequest; var L: TLoadout);
const
  STAT: array[0..2] of string = ('weapon-damage', 'armor', 'skill-tier');
var
  Have, Want: array[0..2] of Integer;
  Attrs: TAttributeArray;
  Mode, Ident, Excl: string;
  HasValue, Pct: Boolean;
  Value: Double;
  Colour, S, R, J, Old, K: Integer;
begin
  if Req.MinRed + Req.MinBlue + Req.MinYellow = 0 then
    Exit;
  Want[0] := Req.MinRed;
  Want[1] := Req.MinBlue;
  Want[2] := Req.MinYellow;
  CountCoreColours(L, Have[0], Have[1], Have[2]);
  for Colour := 0 to 2 do
    for S := 0 to 5 do
    begin
      if Have[Colour] >= Want[Colour] then
        Break;
      if (not L.Filled[S]) or (L.Slots[S].Uid >= 0) then
        Continue;
      for R := 0 to High(L.Slots[S].Rolls) do
      begin
        if (L.Slots[S].Rolls[R].SlotKind <> 'core') or (L.Slots[S].Rolls[R].StatId = STAT[Colour]) then
          Continue;
        { Ne pas retirer une couleur dont on a juste le nombre voulu. }
        Old := -1;
        for K := 0 to 2 do
          if L.Slots[S].Rolls[R].StatId = STAT[K] then
            Old := K;
        if (Old >= 0) and (Have[Old] <= Want[Old]) then
          Continue;
        ParseSlotSpec(SpecText(L.Slots[S], 'core', L.Slots[S].Rolls[R].SlotIndex),
          Mode, Ident, HasValue, Value, Pct, Excl);
        if Mode <> 'type' then
          Continue;
        Attrs := Cat.AttributesMatching(Ident, Excl);
        for J := 0 to High(Attrs) do
          if Attrs[J].StatId = STAT[Colour] then
          begin
            SetLength(L.Slots[S].Rolls, Length(L.Slots[S].Rolls));
            L.Slots[S].Rolls[R].AttributeId := Attrs[J].Id;
            L.Slots[S].Rolls[R].StatId := Attrs[J].StatId;
            L.Slots[S].Rolls[R].Value := Attrs[J].RangeMax;
            L.Slots[S].Rolls[R].IsPercent := Attrs[J].IsPercent;
            Inc(Have[Colour]);
            if Old >= 0 then
              Dec(Have[Old]);
            Break;
          end;
        Break;
      end;
    end;
end;

procedure TuneBuild(Cat: TCatalog; const Req: TBuildRequest; var L: TLoadout);
var
  Pass, S: Integer;
  Changed: Boolean;
begin
  ColourCores(Cat, Req, L);
  for Pass := 1 to 3 do
  begin
    Changed := False;
    for S := 0 to 5 do
      if L.Filled[S] then
      begin
        if Req.RequiredTalent[S] = '' then
          Changed := TuneTalent(Cat, Req, L, L.Slots[S]) or Changed;
        Changed := TuneRolls(Cat, Req, L, L.Slots[S]) or Changed;
      end;
    if L.HasPrimary then
    begin
      if Req.RequiredWeaponTalent = '' then
        Changed := TuneTalent(Cat, Req, L, L.Primary) or Changed;
      Changed := TuneRolls(Cat, Req, L, L.Primary) or Changed;
    end;
    if not Changed then
      Break;
  end;
end;

procedure TunePosition(Cat: TCatalog; const Req: TBuildRequest; var L: TLoadout; Position: Integer);
begin
  if (Position >= 0) and (Position <= 5) then
  begin
    if Req.RequiredTalent[Position] = '' then
      TuneTalent(Cat, Req, L, L.Slots[Position]);
    TuneRolls(Cat, Req, L, L.Slots[Position]);
  end
  else if Position = POS_PRIMARY then
  begin
    if Req.RequiredWeaponTalent = '' then
      TuneTalent(Cat, Req, L, L.Primary);
    TuneRolls(Cat, Req, L, L.Primary);
  end;
end;

end.
