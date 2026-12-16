unit uSynergy;

{ Conditions d'activation des talents. Le texte du jeu dit ce qu'un talent
  demande (une classe d'arme, une cible sous effet de statut, des compétences…) ;
  le facteur renvoyé ici ajuste la durée d'activité supposée par le modèle.
  Les valeurs sont des hypothèses, sauf les restrictions de classe d'arme. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Math;

type
  TSynergySource = (ssStatus, ssPulse, ssBonusArmor);
  TSynergySources = set of TSynergySource;

  TSynergyContext = record
    Enabled: Boolean;
    WeaponClass: string;      { arme tenue }
    SecondClass: string;      { autre arme principale, '' si aucune }
    CritChance: Double;
    SkillTier: Double;
    Sources: TSynergySources;
  end;

function SynergyFactor(const Talent: string; const Ctx: TSynergyContext): Double;
{ Phrase à afficher quand le facteur diffère de 1, sinon ''. }
function SynergyNote(const Talent, Caption: string; const Ctx: TSynergyContext): string;
function TalentSources(const Talent: string): TSynergySources;
{ Classe d'arme qu'il faut tenir pour que le talent serve, '' si indifférent. }
function RequiredWeaponClass(const Talent: string): string;
{ Secondes de charge avant chaque tir (Nemesis), 0 pour un talent ordinaire. }
function ChargeTime(const Talent: string): Double;
{ Deux compétences conseillées (noms anglais du catalogue) et la raison. }
procedure SuggestSkills(const Talents: array of string; const Objective: string;
  SkillTier: Double; out Skill1, Skill2, Reason: string);

implementation

type
  TNeed = (ndNone, ndRifles, ndMarksman, ndShotgunOrMarksman, ndCrit, ndStatus,
    ndPulse, ndBonusArmor, ndSkills, ndNoSkills, ndConcussion, ndCharge);
  TRule = record
    Name: string;
    Need: TNeed;
    Sources: TSynergySources;
  end;

const
  { Table fixe : le score la consulte des dizaines de milliers de fois. }
  RULES: array[0..34] of TRule = (
    (Name: 'Dead Man''s Hand'; Need: ndRifles; Sources: []),
    (Name: 'On Point'; Need: ndRifles; Sources: []),
    (Name: 'Headache'; Need: ndMarksman; Sources: []),
    (Name: 'Opportunistic'; Need: ndShotgunOrMarksman; Sources: []),
    (Name: 'Obliterate'; Need: ndCrit; Sources: []),
    (Name: 'Wicked'; Need: ndStatus; Sources: []),
    (Name: 'Pressure Point'; Need: ndStatus; Sources: []),
    (Name: 'Symptom Aggravator'; Need: ndStatus; Sources: []),
    (Name: 'Rules of Engagement'; Need: ndStatus; Sources: []),
    (Name: 'Shock and Awe'; Need: ndStatus; Sources: []),
    (Name: 'Spotter'; Need: ndPulse; Sources: []),
    (Name: 'Flatline'; Need: ndPulse; Sources: []),
    (Name: 'Intimidate'; Need: ndBonusArmor; Sources: []),
    (Name: 'Spark'; Need: ndSkills; Sources: []),
    (Name: 'Tech Support'; Need: ndSkills; Sources: []),
    (Name: 'Combined Arms'; Need: ndSkills; Sources: []),
    (Name: 'Kinetic Momentum'; Need: ndSkills; Sources: []),
    (Name: 'Streamline'; Need: ndNoSkills; Sources: []),
    (Name: 'Concussion'; Need: ndConcussion; Sources: []),
    (Name: 'Bleeding Edge'; Need: ndNone; Sources: [ssStatus]),
    (Name: 'Spontaneous Combustion'; Need: ndNone; Sources: [ssStatus]),
    (Name: 'Septic Shock'; Need: ndNone; Sources: [ssStatus]),
    (Name: 'Dragon''s Breath'; Need: ndNone; Sources: [ssStatus]),
    (Name: 'Foam at the Mouth'; Need: ndNone; Sources: [ssStatus]),
    (Name: 'Immobilize'; Need: ndNone; Sources: [ssStatus]),
    (Name: 'Regicide'; Need: ndNone; Sources: [ssStatus]),
    (Name: 'The Trap'; Need: ndNone; Sources: [ssStatus]),
    (Name: 'Ortiz Incinerator Turret Prototype'; Need: ndNone; Sources: [ssStatus]),
    (Name: 'Heartstopper'; Need: ndNone; Sources: [ssPulse, ssBonusArmor]),
    (Name: 'Adrenaline Rush'; Need: ndNone; Sources: [ssBonusArmor]),
    (Name: 'Bloodsucker'; Need: ndNone; Sources: [ssBonusArmor]),
    (Name: 'Galvanize'; Need: ndNone; Sources: [ssBonusArmor]),
    (Name: 'Leadership'; Need: ndNone; Sources: [ssBonusArmor]),
    (Name: 'Over-engineered'; Need: ndNone; Sources: [ssBonusArmor]),
    { Le Nemesis inflige 0 à 100 % selon la durée de charge : c'est un délai
      avant chaque tir, pas un bonus de dégâts. }
    (Name: 'Electromagnetic Accelerator'; Need: ndCharge; Sources: []));

{ Indice de la règle, -1 si aucune. « Perfect X » suit la règle de « X ». }
function RuleOf(const Talent: string): Integer;
var
  P: PChar;
  I: Integer;
begin
  Result := -1;
  if Talent = '' then
    Exit;
  P := PChar(Talent);
  if StrLIComp(P, 'perfectly ', 10) = 0 then
    Inc(P, 10)
  else if StrLIComp(P, 'perfect ', 8) = 0 then
    Inc(P, 8);
  for I := 0 to High(RULES) do
    if StrIComp(P, PChar(RULES[I].Name)) = 0 then
      Exit(I);
end;

function NeedOf(const Talent: string): TNeed;
var
  I: Integer;
begin
  I := RuleOf(Talent);
  if I < 0 then
    Result := ndNone
  else
    Result := RULES[I].Need;
end;

function RequiredWeaponClass(const Talent: string): string;
begin
  case NeedOf(Talent) of
    ndRifles: Result := 'rifle';
    ndMarksman: Result := 'marksman-rifle';
  else
    Result := '';
  end;
end;

function ChargeTime(const Talent: string): Double;
const
  NEMESIS_CHARGE = 1.0;   { hypothèse : charge complète d'environ une seconde }
begin
  if NeedOf(Talent) = ndCharge then
    Result := NEMESIS_CHARGE
  else
    Result := 0;
end;

function TalentSources(const Talent: string): TSynergySources;
var
  I: Integer;
begin
  I := RuleOf(Talent);
  if I < 0 then
    Result := []
  else
    Result := RULES[I].Sources;
end;

function SynergyFactor(const Talent: string; const Ctx: TSynergyContext): Double;
var
  Tier: Double;
begin
  Result := 1;
  if not Ctx.Enabled then
    Exit;
  Tier := Max(0, Min(3, Ctx.SkillTier));
  case NeedOf(Talent) of
    ndRifles:
      if (Ctx.WeaponClass <> 'rifle') and (Ctx.WeaponClass <> 'marksman-rifle') then
        Result := 0;
    ndMarksman:
      if Ctx.WeaponClass <> 'marksman-rifle' then
        Result := 0;
    ndShotgunOrMarksman:
      if (Ctx.WeaponClass <> 'shotgun') and (Ctx.WeaponClass <> 'marksman-rifle') then
      begin
        if (Ctx.SecondClass = 'shotgun') or (Ctx.SecondClass = 'marksman-rifle') then
          Result := 0.5
        else
          Result := 0;
      end;
    ndCrit:
      Result := Max(0.3, Min(1.25, Ctx.CritChance / 40));
    ndStatus:
      if ssStatus in Ctx.Sources then
        Result := 1.25
      else
        Result := 0.85;
    ndPulse:
      if ssPulse in Ctx.Sources then
        Result := 1.4
      else
        Result := 0.8;
    ndBonusArmor:
      if ssBonusArmor in Ctx.Sources then
        Result := 1.5
      else
        Result := 0.6;
    ndSkills:
      Result := 0.6 + 0.2 * Tier;
    ndNoSkills:
      Result := 1 - 0.2 * Tier;
    ndConcussion:
      if Ctx.WeaponClass = 'marksman-rifle' then
        Result := 1.3
      else if Ctx.WeaponClass <> 'rifle' then
        Result := 0.8;
    ndCharge:
      Result := 0;
  end;
end;

function SynergyNote(const Talent, Caption: string; const Ctx: TSynergyContext): string;
var
  F: Double;
begin
  Result := '';
  F := SynergyFactor(Talent, Ctx);
  if Abs(F - 1) < 0.01 then
    Exit;
  case NeedOf(Talent) of
    ndRifles:
      Result := Caption + ' : sans effet, il faut un fusil ou un fusil de précision en main.';
    ndMarksman:
      Result := Caption + ' : sans effet, il faut un fusil de précision en main.';
    ndShotgunOrMarksman:
      if F = 0 then
        Result := Caption + ' : sans effet, il faut un fusil à pompe ou de précision.'
      else
        Result := Caption + ' : ne sert qu''avec l''arme secondaire.';
    ndCrit:
      if F > 1 then
        Result := Caption + ' : renforcé par votre chance de critique élevée.'
      else
        Result := Caption + ' : freiné, la chance de critique est faible.';
    ndStatus:
      if F > 1 then
        Result := Caption + ' : synergie, une pièce applique déjà des effets de statut.'
      else
        Result := Caption + ' : demande un effet de statut (prévoir la compétence adaptée).';
    ndPulse:
      if F > 1 then
        Result := Caption + ' : synergie, une pièce marque déjà les ennemis.'
      else
        Result := Caption + ' : demande des ennemis marqués (prévoir une Impulsion).';
    ndBonusArmor:
      if F > 1 then
        Result := Caption + ' : synergie, une pièce donne de l''armure supplémentaire.'
      else
        Result := Caption + ' : aucune source d''armure supplémentaire dans le set.';
    ndSkills:
      if F > 1 then
        Result := Caption + ' : renforcé par le palier de compétence.'
      else
        Result := Caption + ' : freiné, le palier de compétence est bas.';
    ndNoSkills:
      Result := Caption + ' : freiné, les compétences déployées coupent ce talent.';
    ndConcussion:
      if F > 1 then
        Result := Caption + ' : synergie avec le fusil de précision.'
      else
        Result := Caption + ' : plus court sans fusil ni fusil de précision.';
    ndCharge:
      Result := Caption + ' : chaque tir demande environ 1 s de charge, compté comme un délai et non comme un bonus.';
  end;
end;

procedure SuggestSkills(const Talents: array of string; const Objective: string;
  SkillTier: Double; out Skill1, Skill2, Reason: string);
var
  I: Integer;
  NeedPulse, NeedStatus, NeedDamage: Boolean;
begin
  NeedPulse := False;
  NeedStatus := False;
  NeedDamage := False;
  for I := 0 to High(Talents) do
    case NeedOf(Talents[I]) of
      ndPulse: NeedPulse := True;
      ndStatus: NeedStatus := True;
      ndSkills: NeedDamage := True;
    end;

  if Objective = 'tank' then
  begin
    Skill1 := 'Reinforcer Chem Launcher';
    Skill2 := 'Restorer Hive';
    Reason := 'soin et survie';
  end
  else if (Objective = 'skill') or (SkillTier >= 4) then
  begin
    Skill1 := 'Assault Turret';
    Skill2 := 'Striker Drone';
    Reason := 'dégâts de compétence';
  end
  else
  begin
    Skill1 := 'Scanner Pulse';
    Skill2 := 'Restorer Hive';
    Reason := 'marquage et survie';
  end;

  if NeedDamage and (Objective <> 'skill') and (SkillTier < 4) then
  begin
    Skill2 := 'Striker Drone';
    Reason := 'déclencher les talents liés aux compétences';
  end;
  if NeedStatus then
  begin
    Skill1 := 'Firestarter Chem Launcher';
    Reason := 'appliquer l''effet de statut demandé par un talent';
  end;
  if NeedPulse then
  begin
    if NeedStatus then
      Skill2 := 'Scanner Pulse'
    else
      Skill1 := 'Scanner Pulse';
    Reason := 'déclencher les talents actifs';
  end;
end;

end.
