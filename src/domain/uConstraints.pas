unit uConstraints;

{ Contraintes de composition d'un build : quelles pièces sont admises à quelle
  position, ce qu'un build complet doit respecter, et pourquoi une demande ne
  peut pas aboutir.

  Règle du jeu toujours appliquée : au plus un exotique d'armure et un exotique
  d'arme, soit deux exotiques au maximum par équipement. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, uModels, uCatalog, uScoring;

const
  POS_PRIMARY = 6;
  POS_SECONDARY = 7;
  POS_SIDEARM = 8;
  MAX_EXOTICS = 2;

function ExoticGearCount(const L: TLoadout): Integer;
function ExoticWeaponCount(const L: TLoadout): Integer;

{ Renvoie False si la pièce est refusée à cette position (0 à 5 = armure,
  6 à 8 = armes). Une pièce de la base complète dont le talent est libre reçoit
  ici le talent imposé. }
function AdmitCandidate(Cat: TCatalog; const Req: TBuildRequest; Position: Integer;
  var It: TItem): Boolean;

{ Manque restant pour les contraintes d'armure (0 = tout est respecté). }
function ArmorDeficit(const L: TLoadout; const Req: TBuildRequest): Double;
{ Manque restant pour les valeurs minimales demandées (0 = atteintes). }
function StatDeficit(const Score: TScore; const Req: TBuildRequest): Double;
function HasStatMinimums(const Req: TBuildRequest): Boolean;

{ Explique pourquoi la demande ne peut pas aboutir avec ce stock. }
procedure DiagnoseRequest(Cat: TCatalog; const Pool: array of TItem;
  const Req: TBuildRequest; Messages: TStrings);

function EffectiveSetPieces(const Req: TBuildRequest): Integer;
function EffectiveSet2Pieces(const Req: TBuildRequest): Integer;
function EffectiveBrand2Pieces(const Req: TBuildRequest): Integer;

procedure CountCoreColours(const L: TLoadout; out RedN, BlueN, YellowN: Integer);

implementation

function ExoticGearCount(const L: TLoadout): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to 5 do
    if L.Filled[I] and L.Slots[I].IsExotic then
      Inc(Result);
end;

function ExoticWeaponCount(const L: TLoadout): Integer;
begin
  Result := 0;
  if L.HasPrimary and L.Primary.IsExotic then
    Inc(Result);
  if L.HasSecondary and L.Secondary.IsExotic then
    Inc(Result);
  if L.HasSidearm and L.Sidearm.IsExotic then
    Inc(Result);
end;

function EffectiveSetPieces(const Req: TBuildRequest): Integer;
begin
  if Req.RequireSetPieces > 0 then
    Result := Req.RequireSetPieces
  else
    Result := 4;
end;

function EffectiveSet2Pieces(const Req: TBuildRequest): Integer;
begin
  if Req.RequireSet2Pieces > 0 then
    Result := Req.RequireSet2Pieces
  else
    Result := 2;
end;

function EffectiveBrand2Pieces(const Req: TBuildRequest): Integer;
begin
  Result := Max(1, Req.RequireBrand2Pieces);
end;

function Excluded(const Req: TBuildRequest; const RefId: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Req.ExcludedRefs) do
    if Req.ExcludedRefs[I] = RefId then
      Exit(True);
  Result := False;
end;

{ Le talent imposé convient si la pièce le porte déjà, ou si son emplacement de
  talent est libre et compatible (pièce de la base complète uniquement). }
function ApplyRequiredTalent(Cat: TCatalog; var It: TItem; const Talent: string): Boolean;
var
  S: Integer;
  Mode, Ident, Excl: string;
  HasValue, Pct: Boolean;
  Value: Double;
begin
  if Talent = '' then
    Exit(True);
  if SameText(It.Talent, Talent) then
    Exit(True);
  Result := False;
  if It.Uid >= 0 then
    Exit;
  for S := 0 to High(It.Specs) do
    if It.Specs[S].Kind = 'talent' then
    begin
      ParseSlotSpec(It.Specs[S].Spec, Mode, Ident, HasValue, Value, Pct, Excl);
      if (Mode = 'type') and HasToken(Cat.TalentByName(Talent).Compatibility, Ident) then
      begin
        It.Talent := Talent;
        Exit(True);
      end;
    end;
end;

function AdmitCandidate(Cat: TCatalog; const Req: TBuildRequest; Position: Integer;
  var It: TItem): Boolean;
var
  Wanted: string;
begin
  Result := False;
  if Excluded(Req, It.RefId) then
    Exit;
  if Req.ForbidNamed and It.IsNamed then
    Exit;
  if Position <= 5 then
  begin
    if Req.ForbidExoticGear and It.IsExotic then
      Exit;
    if (Req.LockedUid[Position] <> 0) and (It.Uid <> Req.LockedUid[Position]) then
      Exit;
    if (Req.LockedRef[Position] <> '') and (It.RefId <> Req.LockedRef[Position]) then
      Exit;
    Result := ApplyRequiredTalent(Cat, It, Req.RequiredTalent[Position]);
    Exit;
  end;

  if Req.ForbidExoticWeapon and It.IsExotic then
    Exit;
  Wanted := Req.LockedWeaponRef[Position - POS_PRIMARY];
  if Wanted <> '' then
  begin
    if It.RefId <> Wanted then
      Exit;
  end
  else if (Position <> POS_SIDEARM) and (Req.WeaponClass[Position - POS_PRIMARY] <> '') and
    (It.WeaponClass <> Req.WeaponClass[Position - POS_PRIMARY]) then
    Exit;
  if Position = POS_PRIMARY then
    Exit(ApplyRequiredTalent(Cat, It, Req.RequiredWeaponTalent));
  Result := True;
end;

procedure CountCoreColours(const L: TLoadout; out RedN, BlueN, YellowN: Integer);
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

function ArmorDeficit(const L: TLoadout; const Req: TBuildRequest): Double;
var
  I, RedN, BlueN, YellowN: Integer;
begin
  Result := 0;
  if Req.RequireExoticGear and (ExoticGearCount(L) < 1) then
    Result := Result + 1;
  if Req.RequireSetId <> '' then
    Result := Result + Max(0, EffectiveSetPieces(Req) - PieceCount(L, Req.RequireSetId, True));
  if Req.RequireSet2Id <> '' then
    Result := Result + Max(0, EffectiveSet2Pieces(Req) - PieceCount(L, Req.RequireSet2Id, True));
  if Req.RequireBrandId <> '' then
    Result := Result + Max(0, Max(1, Req.RequireBrandPieces) -
      PieceCount(L, Req.RequireBrandId, False));
  if Req.RequireBrand2Id <> '' then
    Result := Result + Max(0, EffectiveBrand2Pieces(Req) -
      PieceCount(L, Req.RequireBrand2Id, False));
  CountCoreColours(L, RedN, BlueN, YellowN);
  Result := Result + Max(0, Req.MinRed - RedN) + Max(0, Req.MinBlue - BlueN) +
    Max(0, Req.MinYellow - YellowN);
  for I := 0 to 5 do
    if ((Req.LockedRef[I] <> '') or (Req.LockedUid[I] <> 0) or (Req.RequiredTalent[I] <> '')) and
      not L.Filled[I] then
      Result := Result + 1;
end;

function HasStatMinimums(const Req: TBuildRequest): Boolean;
begin
  Result := (Req.MinCritChance > 0) or (Req.MinCritDamage > 0) or (Req.MinArmor > 0) or
    (Req.MinSkillTier > 0);
end;

function Shortfall(Actual, Wanted: Double): Double;
begin
  if (Wanted <= 0) or (Actual >= Wanted - 0.001) then
    Exit(0);
  Result := 0.05 + (Wanted - Actual) / Wanted;
end;

function StatDeficit(const Score: TScore; const Req: TBuildRequest): Double;
begin
  Result := Shortfall(Score.CritChance, Req.MinCritChance) +
    Shortfall(Score.CritDamage, Req.MinCritDamage) +
    Shortfall(Score.Armor, Req.MinArmor) +
    Shortfall(Score.SkillTier, Req.MinSkillTier);
end;

function CoreTotal(const Req: TBuildRequest): Integer;
begin
  Result := Req.MinRed + Req.MinBlue + Req.MinYellow;
end;

procedure DiagnoseRequest(Cat: TCatalog; const Pool: array of TItem;
  const Req: TBuildRequest; Messages: TStrings);

  { Nombre d'emplacements d'armure qui peuvent recevoir cet ensemble / cette marque. }
  function SlotsOffering(const Id: string; IsSet: Boolean): Integer;
  var
    Slot, I: Integer;
    It: TItem;
    Found: Boolean;
  begin
    Result := 0;
    for Slot := 0 to 5 do
    begin
      Found := False;
      for I := 0 to High(Pool) do
      begin
        if (Pool[I].Kind = 'weapon') or (GearSlotIndex(Pool[I].Slot) <> Slot) then
          Continue;
        if IsSet and (Pool[I].SetId <> Id) then
          Continue;
        if (not IsSet) and (Pool[I].BrandId <> Id) then
          Continue;
        It := Pool[I];
        if AdmitCandidate(Cat, Req, Slot, It) then
          Found := True;
      end;
      if Found then
        Inc(Result);
    end;
  end;

  procedure CheckGroup(const Id, Name: string; IsSet: Boolean; Wanted: Integer);
  var
    Offered: Integer;
  begin
    if Id = '' then
      Exit;
    Offered := SlotsOffering(Id, IsSet);
    if Offered < Wanted then
      Messages.Add(Format('%s : %d pièce(s) demandée(s), mais seuls %d emplacement(s) peuvent en recevoir une.',
        [Name, Wanted, Offered]));
  end;

  function PositionName(Position: Integer): string;
  begin
    case Position of
      0..5: Result := FrSlot(GEAR_SLOT_IDS[Position]);
      POS_PRIMARY: Result := FrSlot('primary');
      POS_SECONDARY: Result := FrSlot('secondary');
    else
      Result := FrSlot('sidearm');
    end;
  end;

  function PositionHasCandidate(Position: Integer): Boolean;
  var
    I: Integer;
    It: TItem;
  begin
    for I := 0 to High(Pool) do
    begin
      if Position <= 5 then
      begin
        if (Pool[I].Kind = 'weapon') or (GearSlotIndex(Pool[I].Slot) <> Position) then
          Continue;
      end
      else if (Pool[I].Kind <> 'weapon') or
        ((Position = POS_SIDEARM) <> (Pool[I].SlotType = 'sidearm')) then
        Continue;
      It := Pool[I];
      if AdmitCandidate(Cat, Req, Position, It) then
        Exit(True);
    end;
    Result := False;
  end;

var
  Position, LockedExGear, LockedExWeap, Total: Integer;
  Constrained: Boolean;
  I: Integer;
begin
  if Req.RequireExoticGear and Req.ForbidExoticGear then
    Messages.Add('Exotique d''armure à la fois exigé et interdit.');
  if Req.RequireExoticWeapon and Req.ForbidExoticWeapon then
    Messages.Add('Exotique d''arme à la fois exigé et interdit.');

  LockedExGear := 0;
  LockedExWeap := 0;
  for Position := 0 to 5 do
    for I := 0 to High(Pool) do
      if Pool[I].IsExotic and (Pool[I].Kind <> 'weapon') and
        (Req.LockedRef[Position] = Pool[I].RefId) then
      begin
        Inc(LockedExGear);
        Break;
      end;
  for Position := 0 to 2 do
    for I := 0 to High(Pool) do
      if Pool[I].IsExotic and (Pool[I].Kind = 'weapon') and
        (Req.LockedWeaponRef[Position] = Pool[I].RefId) then
      begin
        Inc(LockedExWeap);
        Break;
      end;
  if LockedExGear > 1 then
    Messages.Add('Plusieurs exotiques d''armure sont imposés : le jeu n''en autorise qu''un.');
  if LockedExWeap > 1 then
    Messages.Add('Plusieurs armes exotiques sont imposées : le jeu n''en autorise qu''une.');

  Total := 0;
  if Req.RequireSetId <> '' then
    Inc(Total, EffectiveSetPieces(Req));
  if Req.RequireSet2Id <> '' then
    Inc(Total, EffectiveSet2Pieces(Req));
  if Req.RequireBrandId <> '' then
    Inc(Total, Max(1, Req.RequireBrandPieces));
  if Req.RequireBrand2Id <> '' then
    Inc(Total, EffectiveBrand2Pieces(Req));
  { NinjaBike ajoute une pièce à chaque groupe : la limite de six n'est qu'un avertissement. }
  if Total > 6 then
    Messages.Add(Format('Les ensembles et marques exigés demandent %d pièces pour 6 emplacements.', [Total]));
  if CoreTotal(Req) > 6 then
    Messages.Add(Format('Les cœurs exigés font %d pour 6 emplacements.', [CoreTotal(Req)]));

  if Req.RequireSetId <> '' then
    CheckGroup(Req.RequireSetId, Cat.Localized(Cat.SetById(Req.RequireSetId).Name,
      Cat.SetById(Req.RequireSetId).NameFr), True, EffectiveSetPieces(Req));
  if Req.RequireSet2Id <> '' then
    CheckGroup(Req.RequireSet2Id, Cat.Localized(Cat.SetById(Req.RequireSet2Id).Name,
      Cat.SetById(Req.RequireSet2Id).NameFr), True, EffectiveSet2Pieces(Req));
  if Req.RequireBrandId <> '' then
    CheckGroup(Req.RequireBrandId, Cat.Localized(Cat.BrandById(Req.RequireBrandId).Name,
      Cat.BrandById(Req.RequireBrandId).NameFr), False, Max(1, Req.RequireBrandPieces));
  if Req.RequireBrand2Id <> '' then
    CheckGroup(Req.RequireBrand2Id, Cat.Localized(Cat.BrandById(Req.RequireBrand2Id).Name,
      Cat.BrandById(Req.RequireBrand2Id).NameFr), False, EffectiveBrand2Pieces(Req));

  for Position := 0 to POS_SIDEARM do
  begin
    if Position <= 5 then
      Constrained := (Req.LockedRef[Position] <> '') or (Req.LockedUid[Position] <> 0) or
        (Req.RequiredTalent[Position] <> '')
    else
      Constrained := (Req.LockedWeaponRef[Position - POS_PRIMARY] <> '') or
        ((Position = POS_PRIMARY) and ((Req.WeaponClass[0] <> '') or
        (Req.RequiredWeaponTalent <> ''))) or
        ((Position = POS_SECONDARY) and (Req.WeaponClass[1] <> ''));
    if Constrained and not PositionHasCandidate(Position) then
      Messages.Add(PositionName(Position) +
        ' : aucune pièce disponible ne satisfait à la fois la pièce, le talent, la classe et les exclusions.');
  end;

  if HasStatMinimums(Req) then
    Messages.Add('Les valeurs minimales demandées (critique, armure, palier) sont peut-être hors d''atteinte : essayez de les baisser.');
end;

end.
