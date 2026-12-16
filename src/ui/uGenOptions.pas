unit uGenOptions;

{ Réglages avancés du générateur : pièces et talents imposés, contraintes de
  composition, exclusions et hypothèses du calcul. La fiche .lfm porte les
  onglets et les boutons ; les lignes sont construites ici. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Dialogs, StdCtrls, ExtCtrls, ComCtrls,
  uModels, uCatalog;

type
  TfrmGenOptions = class(TForm)
    Pages: TPageControl;
    tsPieces: TTabSheet;
    tsRules: TTabSheet;
    tsExclude: TTabSheet;
    tsModel: TTabSheet;
    pnlButtons: TPanel;
    btnReset: TButton;
    btnOk: TButton;
    btnCancel: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure ResetClick(Sender: TObject);
  private
    FCat: TCatalog;
    { Identifiants alignés sur les listes déroulantes, l'entrée 0 valant « libre ». }
    FIds: TList;
    FExcluded: TStringList;
    cbPiece: array[0..8] of TComboBox;
    cbTalent: array[0..8] of TComboBox;
    cbClass: array[0..1] of TComboBox;
    cbSetPieces, cbSet2, cbSet2Pieces, cbBrand2, cbBrand2Pieces: TComboBox;
    cbRed, cbBlue, cbYellow: TComboBox;
    edCrit, edCritDamage, edArmor, edTier: TEdit;
    ckNoExoGear, ckNoExoWeapon, ckNoNamed, ckSynergy: TCheckBox;
    cbItem: TComboBox;
    lbExcluded: TListBox;
    cbHeadshot, cbResults, cbDifference: TComboBox;
    edWeight: array[0..3] of TEdit;
    function AddLabel(Parent_: TWinControl; X, Y, W: Integer; const ACaption: string): TLabel;
    function AddCombo(Parent_: TWinControl; X, Y, W: Integer): TComboBox;
    function AddEdit(Parent_: TWinControl; X, Y, W: Integer): TEdit;
    function AddCheck(Parent_: TWinControl; X, Y, W: Integer; const ACaption: string): TCheckBox;
    procedure BuildPiecesPage;
    procedure BuildRulesPage;
    procedure BuildExcludePage;
    procedure BuildModelPage;
    procedure ExcludeClick(Sender: TObject);
    procedure RemoveClick(Sender: TObject);
    { Entries contient « libellé <tab> identifiant ». }
    procedure FillIds(Combo: TComboBox; Entries: TStringList; const FreeCaption: string);
    function SelectedId(Combo: TComboBox): string;
    procedure SelectId(Combo: TComboBox; const Id: string);
    function ItemLabel(const It: TItem): string;
    procedure CollectTalents(APosition: Integer; Entries: TStringList);
    procedure RefreshExcluded;
    procedure LoadFrom(const Options: TBuildRequest; ResultCount: Integer);
    procedure StoreTo(var Options: TBuildRequest; out ResultCount: Integer);
  public
    { True si l'utilisateur valide ; Options et ResultCount sont alors mis à jour. }
    function Execute(Cat: TCatalog; var Options: TBuildRequest; var ResultCount: Integer): Boolean;
  end;

implementation

uses
  Math;

{$R *.lfm}

const
  CLASS_IDS: array[0..5] of string = ('assault-rifle', 'lmg', 'smg', 'rifle',
    'marksman-rifle', 'shotgun');
  HEADSHOT_CAPS: array[0..6] of Integer = (0, 10, 20, 30, 40, 50, 60);
  RESULT_COUNTS: array[0..2] of Integer = (5, 10, 15);

type
  TIdHolder = class
    Ids: TStringList;
    destructor Destroy; override;
  end;

destructor TIdHolder.Destroy;
begin
  Ids.Free;
  inherited Destroy;
end;

procedure TfrmGenOptions.FormCreate(Sender: TObject);
begin
  FIds := TList.Create;
  FExcluded := TStringList.Create;
end;

procedure TfrmGenOptions.FormDestroy(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to FIds.Count - 1 do
    TObject(FIds[I]).Free;
  FIds.Free;
  FExcluded.Free;
end;

function TfrmGenOptions.AddLabel(Parent_: TWinControl; X, Y, W: Integer; const ACaption: string): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := Parent_;
  Result.AutoSize := False;
  Result.WordWrap := True;
  Result.SetBounds(X, Y, W, 22);
  Result.Caption := ACaption;
end;

function TfrmGenOptions.AddCombo(Parent_: TWinControl; X, Y, W: Integer): TComboBox;
begin
  Result := TComboBox.Create(Self);
  Result.Parent := Parent_;
  Result.Style := csDropDownList;
  Result.DropDownCount := 20;
  Result.SetBounds(X, Y, W, 28);
end;

function TfrmGenOptions.AddEdit(Parent_: TWinControl; X, Y, W: Integer): TEdit;
begin
  Result := TEdit.Create(Self);
  Result.Parent := Parent_;
  Result.SetBounds(X, Y, W, 28);
end;

function TfrmGenOptions.AddCheck(Parent_: TWinControl; X, Y, W: Integer; const ACaption: string): TCheckBox;
begin
  Result := TCheckBox.Create(Self);
  Result.Parent := Parent_;
  Result.SetBounds(X, Y, W, 24);
  Result.Caption := ACaption;
end;

procedure TfrmGenOptions.FillIds(Combo: TComboBox; Entries: TStringList; const FreeCaption: string);
var
  Holder: TIdHolder;
  I, P: Integer;
  Line: string;
begin
  Holder := TIdHolder.Create;
  Holder.Ids := TStringList.Create;
  FIds.Add(Holder);
  Entries.Sort;
  Combo.Items.BeginUpdate;
  try
    Combo.Items.Clear;
    Combo.Items.Add(FreeCaption);
    Holder.Ids.Add('');
    for I := 0 to Entries.Count - 1 do
    begin
      Line := Entries[I];
      P := Pos(#9, Line);
      Combo.Items.Add(Copy(Line, 1, P - 1));
      Holder.Ids.Add(Copy(Line, P + 1, MaxInt));
    end;
  finally
    Combo.Items.EndUpdate;
  end;
  Combo.Tag := FIds.Count;   { 0 = liste sans identifiants }
  Combo.ItemIndex := 0;
end;

function TfrmGenOptions.SelectedId(Combo: TComboBox): string;
var
  Ids: TStringList;
begin
  Result := '';
  if (Combo = nil) or (Combo.Tag <= 0) then
    Exit;
  Ids := TIdHolder(FIds[Combo.Tag - 1]).Ids;
  if (Combo.ItemIndex > 0) and (Combo.ItemIndex < Ids.Count) then
    Result := Ids[Combo.ItemIndex];
end;

procedure TfrmGenOptions.SelectId(Combo: TComboBox; const Id: string);
var
  Index: Integer;
begin
  if (Combo = nil) or (Combo.Tag <= 0) then
    Exit;
  Index := 0;
  if Id <> '' then
    Index := Max(0, TIdHolder(FIds[Combo.Tag - 1]).Ids.IndexOf(Id));
  Combo.ItemIndex := Index;
end;

function TfrmGenOptions.ItemLabel(const It: TItem): string;
begin
  Result := FCat.Localized(It.Name, It.NameFr);
  if It.Kind = 'weapon' then
    Result := Result + ' — ' + FrClass(It.WeaponClass);
  if It.IsExotic then
    Result := Result + ' (exotique)';
end;

{ Talents qu'au moins une pièce de cette position peut porter. }
procedure TfrmGenOptions.CollectTalents(APosition: Integer; Entries: TStringList);
var
  Seen: TStringList;

  procedure Offer(const Name: string);
  begin
    if (Name = '') or (Seen.IndexOf(Name) >= 0) then
      Exit;
    Seen.Add(Name);
    Entries.Add(FCat.TalentCaption(Name) + #9 + Name);
  end;

  procedure Scan(const It: TItem);
  var
    S, T: Integer;
    Mode, Ident, Excl: string;
    HasValue, Pct: Boolean;
    Value: Double;
  begin
    for S := 0 to High(It.Specs) do
      if It.Specs[S].Kind = 'talent' then
      begin
        ParseSlotSpec(It.Specs[S].Spec, Mode, Ident, HasValue, Value, Pct, Excl);
        if Mode = 'fixed' then
          Offer(Ident)
        else if Mode = 'type' then
          for T := 0 to High(FCat.Talents) do
            if HasToken(FCat.Talents[T].Compatibility, Ident) then
              Offer(FCat.Talents[T].Name);
      end;
  end;

var
  I: Integer;
begin
  Seen := TStringList.Create;
  try
    Seen.Sorted := True;
    if APosition <= 5 then
    begin
      for I := 0 to High(FCat.Gear) do
        if GearSlotIndex(FCat.Gear[I].Slot) = APosition then
          Scan(FCat.Gear[I]);
    end
    else
      for I := 0 to High(FCat.Weapons) do
        if FCat.Weapons[I].SlotType <> 'sidearm' then
          Scan(FCat.Weapons[I]);
  finally
    Seen.Free;
  end;
end;

procedure TfrmGenOptions.BuildPiecesPage;
const
  SLOT_IDS: array[0..8] of string = ('mask', 'chest', 'backpack', 'gloves', 'holster',
    'knees', 'primary', 'secondary', 'sidearm');
var
  P, I, Y: Integer;
  Entries: TStringList;
begin
  AddLabel(tsPieces, 150, 10, 300, 'Pièce imposée');
  AddLabel(tsPieces, 470, 10, 160, 'Classe d''arme');
  AddLabel(tsPieces, 640, 10, 310, 'Talent imposé');
  Entries := TStringList.Create;
  try
    for P := 0 to 8 do
    begin
      Y := 36 + P * 40;
      AddLabel(tsPieces, 10, Y + 5, 135, FrSlot(SLOT_IDS[P]));
      cbPiece[P] := AddCombo(tsPieces, 150, Y, 310);
      Entries.Clear;
      if P <= 5 then
      begin
        for I := 0 to High(FCat.Gear) do
          if GearSlotIndex(FCat.Gear[I].Slot) = P then
            Entries.Add(ItemLabel(FCat.Gear[I]) + #9 + FCat.Gear[I].RefId);
      end
      else
        for I := 0 to High(FCat.Weapons) do
          if (FCat.Weapons[I].SlotType = 'sidearm') = (P = 8) then
            Entries.Add(ItemLabel(FCat.Weapons[I]) + #9 + FCat.Weapons[I].RefId);
      FillIds(cbPiece[P], Entries, '(libre)');

      cbTalent[P] := nil;
      if (P = GS_CHEST) or (P = GS_BACKPACK) or (P = 6) then
      begin
        cbTalent[P] := AddCombo(tsPieces, 640, Y, 310);
        Entries.Clear;
        CollectTalents(P, Entries);
        FillIds(cbTalent[P], Entries, '(libre)');
      end;
      if (P = 6) or (P = 7) then
      begin
        cbClass[P - 6] := AddCombo(tsPieces, 470, Y, 160);
        Entries.Clear;
        for I := 0 to High(CLASS_IDS) do
          Entries.Add(FrClass(CLASS_IDS[I]) + #9 + CLASS_IDS[I]);
        FillIds(cbClass[P - 6], Entries, '(toutes)');
      end;
    end;
  finally
    Entries.Free;
  end;
  AddLabel(tsPieces, 10, 410, 930,
    'Une pièce imposée ignore la classe d''arme. Avec la source « Inventaire », la pièce doit être possédée.').Height := 44;
end;

procedure TfrmGenOptions.BuildRulesPage;
var
  I: Integer;
  Entries: TStringList;

  function Numbers(X, Y, W, First, Last: Integer): TComboBox;
  var
    N: Integer;
  begin
    Result := AddCombo(tsRules, X, Y, W);
    for N := First to Last do
      Result.Items.Add(IntToStr(N));
    Result.ItemIndex := 0;
  end;

begin
  AddLabel(tsRules, 10, 17, 330, 'Pièces de l''ensemble choisi sur l''écran principal');
  cbSetPieces := Numbers(350, 12, 80, 2, 4);
  Entries := TStringList.Create;
  try
    AddLabel(tsRules, 10, 57, 160, 'Second ensemble');
    cbSet2 := AddCombo(tsRules, 180, 52, 250);
    for I := 0 to High(FCat.Sets) do
      Entries.Add(FCat.Localized(FCat.Sets[I].Name, FCat.Sets[I].NameFr) + #9 + FCat.Sets[I].Id);
    FillIds(cbSet2, Entries, '(aucun)');
    AddLabel(tsRules, 450, 57, 80, 'pièces');
    cbSet2Pieces := Numbers(540, 52, 80, 2, 4);

    AddLabel(tsRules, 10, 97, 160, 'Seconde marque');
    cbBrand2 := AddCombo(tsRules, 180, 92, 250);
    Entries.Clear;
    for I := 0 to High(FCat.Brands) do
      Entries.Add(FCat.Localized(FCat.Brands[I].Name, FCat.Brands[I].NameFr) + #9 + FCat.Brands[I].Id);
    FillIds(cbBrand2, Entries, '(aucune)');
    AddLabel(tsRules, 450, 97, 80, 'pièces');
    cbBrand2Pieces := Numbers(540, 92, 80, 1, 3);
  finally
    Entries.Free;
  end;

  AddLabel(tsRules, 10, 147, 160, 'Cœurs rouges au moins');
  cbRed := Numbers(180, 142, 70, 0, 6);
  AddLabel(tsRules, 270, 147, 80, 'bleus');
  cbBlue := Numbers(350, 142, 70, 0, 6);
  AddLabel(tsRules, 450, 147, 80, 'jaunes');
  cbYellow := Numbers(540, 142, 70, 0, 6);

  AddLabel(tsRules, 10, 197, 290, 'Chance de coup critique minimale (%)');
  edCrit := AddEdit(tsRules, 310, 192, 120);
  AddLabel(tsRules, 10, 237, 290, 'Dégâts critiques minimaux (%)');
  edCritDamage := AddEdit(tsRules, 310, 232, 120);
  AddLabel(tsRules, 10, 277, 290, 'Armure minimale (hors armure de base)');
  edArmor := AddEdit(tsRules, 310, 272, 120);
  AddLabel(tsRules, 10, 317, 290, 'Palier de compétence minimal (0 à 6)');
  edTier := AddEdit(tsRules, 310, 312, 120);
  AddLabel(tsRules, 10, 360, 900,
    'Champ vide = pas de contrainte. La chance de critique compte l''armure, la montre et la spécialisation, pas l''arme.').Height := 44;
end;

procedure TfrmGenOptions.BuildExcludePage;
var
  I: Integer;
  Entries: TStringList;
  Button: TButton;
begin
  ckNoExoGear := AddCheck(tsExclude, 10, 12, 300, 'Aucun exotique d''armure');
  ckNoExoWeapon := AddCheck(tsExclude, 320, 12, 300, 'Aucune arme exotique');
  ckNoNamed := AddCheck(tsExclude, 630, 12, 300, 'Aucune pièce nommée');
  AddLabel(tsExclude, 10, 52, 400, 'Pièce ou arme à ne jamais proposer');
  cbItem := AddCombo(tsExclude, 10, 76, 520);
  Entries := TStringList.Create;
  try
    for I := 0 to High(FCat.Gear) do
      Entries.Add(ItemLabel(FCat.Gear[I]) + #9 + FCat.Gear[I].RefId);
    for I := 0 to High(FCat.Weapons) do
      Entries.Add(ItemLabel(FCat.Weapons[I]) + #9 + FCat.Weapons[I].RefId);
    FillIds(cbItem, Entries, '(choisir)');
  finally
    Entries.Free;
  end;
  Button := TButton.Create(Self);
  Button.Parent := tsExclude;
  Button.SetBounds(540, 76, 130, 28);
  Button.Caption := 'Exclure';
  Button.OnClick := @ExcludeClick;

  lbExcluded := TListBox.Create(Self);
  lbExcluded.Parent := tsExclude;
  lbExcluded.SetBounds(10, 116, 520, 320);
  Button := TButton.Create(Self);
  Button.Parent := tsExclude;
  Button.SetBounds(540, 116, 130, 28);
  Button.Caption := 'Retirer';
  Button.OnClick := @RemoveClick;
end;

procedure TfrmGenOptions.BuildModelPage;
const
  WEIGHT_NAMES: array[0..3] of string = ('DPS', 'Tank', 'Compétence', 'Utilité');
var
  I: Integer;
begin
  ckSynergy := AddCheck(tsModel, 10, 12, 700,
    'Tenir compte des conditions de talents (arme requise, statut, critique, armure bonus…)');

  AddLabel(tsModel, 10, 57, 290, 'Tirs à la tête, au maximum');
  cbHeadshot := AddCombo(tsModel, 310, 52, 220);
  cbHeadshot.Items.Add('Selon la classe d''arme');
  for I := 1 to High(HEADSHOT_CAPS) do
    cbHeadshot.Items.Add(IntToStr(HEADSHOT_CAPS[I]) + ' %');

  AddLabel(tsModel, 10, 107, 700, 'Poids de l''objectif « Personnalisé »');
  for I := 0 to 3 do
  begin
    AddLabel(tsModel, 10 + I * 170, 137, 90, WEIGHT_NAMES[I]);
    edWeight[I] := AddEdit(tsModel, 100 + I * 170, 132, 60);
  end;

  AddLabel(tsModel, 10, 197, 290, 'Nombre de builds proposés');
  cbResults := AddCombo(tsModel, 310, 192, 220);
  for I := 0 to High(RESULT_COUNTS) do
    cbResults.Items.Add(IntToStr(RESULT_COUNTS[I]));

  AddLabel(tsModel, 10, 237, 290, 'Écart minimal entre deux builds');
  cbDifference := AddCombo(tsModel, 310, 232, 220);
  cbDifference.Items.Add('1 pièce');
  for I := 2 to 4 do
    cbDifference.Items.Add(IntToStr(I) + ' pièces');
end;

procedure TfrmGenOptions.ExcludeClick(Sender: TObject);
var
  Id: string;
begin
  Id := SelectedId(cbItem);
  if (Id = '') or (FExcluded.IndexOf(Id) >= 0) then
    Exit;
  FExcluded.Add(Id);
  RefreshExcluded;
end;

procedure TfrmGenOptions.RemoveClick(Sender: TObject);
begin
  if (lbExcluded.ItemIndex < 0) or (lbExcluded.ItemIndex >= FExcluded.Count) then
    Exit;
  FExcluded.Delete(lbExcluded.ItemIndex);
  RefreshExcluded;
end;

procedure TfrmGenOptions.RefreshExcluded;
var
  I, Index: Integer;
begin
  lbExcluded.Items.Clear;
  for I := 0 to FExcluded.Count - 1 do
  begin
    Index := FCat.FindGear(FExcluded[I]);
    if Index >= 0 then
      lbExcluded.Items.Add(ItemLabel(FCat.Gear[Index]))
    else
    begin
      Index := FCat.FindWeapon(FExcluded[I]);
      if Index >= 0 then
        lbExcluded.Items.Add(ItemLabel(FCat.Weapons[Index]))
      else
        lbExcluded.Items.Add(FExcluded[I]);
    end;
  end;
end;

function ReadField(Edit: TEdit; out Value: Double): Boolean;
var
  Pct: Boolean;
begin
  Value := 0;
  if Trim(Edit.Text) = '' then
    Exit(True);
  Result := TryParseNumber(Edit.Text, Value, Pct) and (Value >= 0);
end;

procedure TfrmGenOptions.LoadFrom(const Options: TBuildRequest; ResultCount: Integer);

  function NumberText(Value: Double): string;
  begin
    if Value > 0 then
      Result := FormatFloat('0.##', Value)
    else
      Result := '';
  end;

var
  I: Integer;
begin
  for I := 0 to 5 do
    SelectId(cbPiece[I], Options.LockedRef[I]);
  for I := 0 to 2 do
    SelectId(cbPiece[6 + I], Options.LockedWeaponRef[I]);
  SelectId(cbTalent[GS_CHEST], Options.RequiredTalent[GS_CHEST]);
  SelectId(cbTalent[GS_BACKPACK], Options.RequiredTalent[GS_BACKPACK]);
  SelectId(cbTalent[6], Options.RequiredWeaponTalent);
  SelectId(cbClass[0], Options.WeaponClass[0]);
  SelectId(cbClass[1], Options.WeaponClass[1]);

  if Options.RequireSetPieces > 0 then
    cbSetPieces.ItemIndex := EnsureRange(Options.RequireSetPieces - 2, 0, 2)
  else
    cbSetPieces.ItemIndex := 2;
  SelectId(cbSet2, Options.RequireSet2Id);
  cbSet2Pieces.ItemIndex := EnsureRange(Options.RequireSet2Pieces - 2, 0, 2);
  SelectId(cbBrand2, Options.RequireBrand2Id);
  cbBrand2Pieces.ItemIndex := EnsureRange(Options.RequireBrand2Pieces - 1, 0, 2);
  cbRed.ItemIndex := EnsureRange(Options.MinRed, 0, 6);
  cbBlue.ItemIndex := EnsureRange(Options.MinBlue, 0, 6);
  cbYellow.ItemIndex := EnsureRange(Options.MinYellow, 0, 6);
  edCrit.Text := NumberText(Options.MinCritChance);
  edCritDamage.Text := NumberText(Options.MinCritDamage);
  edArmor.Text := NumberText(Options.MinArmor);
  edTier.Text := NumberText(Options.MinSkillTier);

  ckNoExoGear.Checked := Options.ForbidExoticGear;
  ckNoExoWeapon.Checked := Options.ForbidExoticWeapon;
  ckNoNamed.Checked := Options.ForbidNamed;
  FExcluded.Clear;
  for I := 0 to High(Options.ExcludedRefs) do
    FExcluded.Add(Options.ExcludedRefs[I]);
  RefreshExcluded;

  ckSynergy.Checked := not Options.NoSynergy;
  cbHeadshot.ItemIndex := 0;
  for I := 1 to High(HEADSHOT_CAPS) do
    if Options.HeadshotCapPct = HEADSHOT_CAPS[I] then
      cbHeadshot.ItemIndex := I;
  edWeight[0].Text := FormatFloat('0.##', Options.WDps);
  edWeight[1].Text := FormatFloat('0.##', Options.WTank);
  edWeight[2].Text := FormatFloat('0.##', Options.WSkill);
  edWeight[3].Text := FormatFloat('0.##', Options.WUtil);
  cbResults.ItemIndex := 0;
  for I := 1 to High(RESULT_COUNTS) do
    if ResultCount = RESULT_COUNTS[I] then
      cbResults.ItemIndex := I;
  cbDifference.ItemIndex := EnsureRange(Options.MinDifference - 1, 0, 3);
end;

procedure TfrmGenOptions.StoreTo(var Options: TBuildRequest; out ResultCount: Integer);
var
  I: Integer;
  Id: string;
  Value: Double;
begin
  for I := 0 to 5 do
  begin
    { Un exemplaire précis reste imposé tant que la référence ne change pas. }
    Id := SelectedId(cbPiece[I]);
    if Id <> Options.LockedRef[I] then
      Options.LockedUid[I] := 0;
    Options.LockedRef[I] := Id;
    Options.RequiredTalent[I] := '';
  end;
  for I := 0 to 2 do
    Options.LockedWeaponRef[I] := SelectedId(cbPiece[6 + I]);
  Options.RequiredTalent[GS_CHEST] := SelectedId(cbTalent[GS_CHEST]);
  Options.RequiredTalent[GS_BACKPACK] := SelectedId(cbTalent[GS_BACKPACK]);
  Options.RequiredWeaponTalent := SelectedId(cbTalent[6]);
  Options.WeaponClass[0] := SelectedId(cbClass[0]);
  Options.WeaponClass[1] := SelectedId(cbClass[1]);

  Options.RequireSetPieces := cbSetPieces.ItemIndex + 2;
  Options.RequireSet2Id := SelectedId(cbSet2);
  Options.RequireSet2Pieces := cbSet2Pieces.ItemIndex + 2;
  Options.RequireBrand2Id := SelectedId(cbBrand2);
  Options.RequireBrand2Pieces := cbBrand2Pieces.ItemIndex + 1;
  Options.MinRed := cbRed.ItemIndex;
  Options.MinBlue := cbBlue.ItemIndex;
  Options.MinYellow := cbYellow.ItemIndex;
  ReadField(edCrit, Options.MinCritChance);
  ReadField(edCritDamage, Options.MinCritDamage);
  ReadField(edArmor, Options.MinArmor);
  ReadField(edTier, Options.MinSkillTier);

  Options.ForbidExoticGear := ckNoExoGear.Checked;
  Options.ForbidExoticWeapon := ckNoExoWeapon.Checked;
  Options.ForbidNamed := ckNoNamed.Checked;
  SetLength(Options.ExcludedRefs, FExcluded.Count);
  for I := 0 to FExcluded.Count - 1 do
    Options.ExcludedRefs[I] := FExcluded[I];

  Options.NoSynergy := not ckSynergy.Checked;
  Options.HeadshotCapPct := HEADSHOT_CAPS[Max(0, cbHeadshot.ItemIndex)];
  if ReadField(edWeight[0], Value) then
    Options.WDps := Value;
  if ReadField(edWeight[1], Value) then
    Options.WTank := Value;
  if ReadField(edWeight[2], Value) then
    Options.WSkill := Value;
  if ReadField(edWeight[3], Value) then
    Options.WUtil := Value;
  ResultCount := RESULT_COUNTS[Max(0, cbResults.ItemIndex)];
  Options.MinDifference := cbDifference.ItemIndex + 1;
end;

procedure TfrmGenOptions.FormCloseQuery(Sender: TObject; var CanClose: Boolean);

  procedure Check(Edit: TEdit);
  var
    Value: Double;
  begin
    if CanClose and not ReadField(Edit, Value) then
    begin
      CanClose := False;
      ShowMessage('Valeur numérique invalide : « ' + Edit.Text + ' ».');
    end;
  end;

var
  I: Integer;
begin
  if ModalResult <> mrOk then
    Exit;
  Check(edCrit);
  Check(edCritDamage);
  Check(edArmor);
  Check(edTier);
  for I := 0 to 3 do
    Check(edWeight[I]);
end;

procedure TfrmGenOptions.ResetClick(Sender: TObject);
var
  Fresh: TBuildRequest;
begin
  Fresh := DefaultRequest;
  Fresh.WDps := 1;
  Fresh.WTank := 1;
  Fresh.WSkill := 1;
  Fresh.WUtil := 0.2;
  LoadFrom(Fresh, RESULT_COUNTS[0]);
end;

function TfrmGenOptions.Execute(Cat: TCatalog; var Options: TBuildRequest;
  var ResultCount: Integer): Boolean;
begin
  FCat := Cat;
  BuildPiecesPage;
  BuildRulesPage;
  BuildExcludePage;
  BuildModelPage;
  LoadFrom(Options, ResultCount);
  Pages.ActivePage := tsPieces;
  Result := ShowModal = mrOk;
  if Result then
    StoreTo(Options, ResultCount);
end;

end.
