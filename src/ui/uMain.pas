unit uMain;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls,
  ComCtrls, Grids, Menus, uConfig, uDatabase, uCatalog, uModels, uOptimizer;

type
  TfrmMain = class(TForm)
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    Cfg: TAppConfig;
    Session: TDbSession;
    Cat: TCatalog;
    Inventory: TItemArray;
    Pages: TPageControl;
    Status: TStatusBar;
    Dark: Boolean;
    InvGrid: TStringGrid;
    InvSearch: TEdit;
    RefGrid: TStringGrid;
    RefSearch: TEdit;
    RefKind: TComboBox;
    RefMemo: TMemo;
    GenMemo: TMemo;
    GenList: TListBox;
    GenObjective: TComboBox;
    GenSource: TComboBox;
    GenSet: TComboBox;
    GenBrand: TComboBox;
    GenWatch, GenGroup, GenMods, GenExGear, GenExWeap: TCheckBox;
    SavedGrid: TStringGrid;
    CmpA, CmpB: TComboBox;
    CmpMemo: TMemo;
    HomeInfo: TMemo;
    LastResults: TOptResultArray;
    procedure QuitClick(Sender: TObject);
    procedure ConnectOrWizard;
    procedure ReloadAll;
    procedure SetStatus(const Msg: string);
    procedure BuildMenu;
    procedure BuildPages;
    procedure RefreshHome;
    procedure RefreshInventory;
    procedure RefreshReference;
    procedure RefreshSaved;
    procedure ApplyLook;
    function SelectedInventory: Integer;
    procedure InvAdd(Sender: TObject);
    procedure InvEdit(Sender: TObject);
    procedure InvDelete(Sender: TObject);
    procedure InvFav(Sender: TObject);
    procedure InvSearchChange(Sender: TObject);
    procedure RefSearchChange(Sender: TObject);
    procedure RefSelect(Sender: TObject);
    procedure GenerateClick(Sender: TObject);
    procedure GenListClick(Sender: TObject);
    procedure SaveResultClick(Sender: TObject);
    procedure DuplicatesClick(Sender: TObject);
    procedure RecalClick(Sender: TObject);
    procedure ExportJsonClick(Sender: TObject);
    procedure ImportJsonClick(Sender: TObject);
    procedure BackupClick(Sender: TObject);
    procedure ReloadRefClick(Sender: TObject);
    procedure WizardClick(Sender: TObject);
    procedure CompareClick(Sender: TObject);
    procedure ToggleTheme(Sender: TObject);
    procedure AboutClick(Sender: TObject);
  end;

var
  frmMain: TfrmMain;

implementation

uses
  uTheme, uWizard, uItemEdit, uMigrate, uRepo, uScoring, uAnalysis,
  uExchange, Process;

procedure TfrmMain.QuitClick(Sender: TObject);
begin
  Close;
end;

procedure TfrmMain.SetStatus(const Msg: string);
begin
  if Status <> nil then
    Status.SimpleText := Msg;
end;

procedure TfrmMain.ApplyLook;
begin
  ApplyTheme(Self, Dark);
end;

procedure TfrmMain.BuildMenu;
var
  M: TMainMenu;
  Fichier, Outils, Aide: TMenuItem;
  function AddMenu(const Cap: string): TMenuItem;
  begin
    Result := TMenuItem.Create(Self);
    Result.Caption := Cap;
    M.Items.Add(Result);
  end;
  function Item(Parent: TMenuItem; const Cap: string; Handler: TNotifyEvent): TMenuItem;
  begin
    Result := TMenuItem.Create(Self);
    Result.Caption := Cap;
    Result.OnClick := Handler;
    Parent.Add(Result);
  end;
begin
  M := TMainMenu.Create(Self);
  Fichier := AddMenu('Fichier');
  Item(Fichier, 'Connexion...', @WizardClick);
  Item(Fichier, 'Quitter', @QuitClick);
  Outils := AddMenu('Outils');
  Item(Outils, 'Sauvegarde Firebird...', @BackupClick);
  Item(Outils, 'Recharger la référence', @ReloadRefClick);
  Item(Outils, 'Thème sombre', @ToggleTheme);
  Aide := AddMenu('Aide');
  Item(Aide, 'À propos', @AboutClick);
  Menu := M;
end;

procedure TfrmMain.BuildPages;
var
  Home, Inv, Ref, Gen, Saved, Cmp: TTabSheet;
  B: TButton;
  function Btn(Parent: TWinControl; const Cap: string; X, Y: Integer; Handler: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Parent;
    Result.Caption := Cap;
    Result.Left := X;
    Result.Top := Y;
    Result.Width := 140;
    Result.OnClick := Handler;
  end;
begin
  Pages := TPageControl.Create(Self);
  Pages.Parent := Self;
  Pages.Align := alClient;
  Home := TTabSheet.Create(Self);
  Home.Caption := 'Accueil';
  Home.PageControl := Pages;
  HomeInfo := TMemo.Create(Self);
  HomeInfo.Parent := Home;
  HomeInfo.Align := alClient;
  HomeInfo.ReadOnly := True;
  HomeInfo.ScrollBars := ssVertical;

  Inv := TTabSheet.Create(Self);
  Inv.Caption := 'Inventaire';
  Inv.PageControl := Pages;
  InvSearch := TEdit.Create(Self);
  InvSearch.Parent := Inv;
  InvSearch.Left := 8;
  InvSearch.Top := 8;
  InvSearch.Width := 240;
  InvSearch.OnChange := @InvSearchChange;
  Btn(Inv, 'Ajouter', 260, 6, @InvAdd);
  Btn(Inv, 'Modifier', 408, 6, @InvEdit);
  Btn(Inv, 'Supprimer', 556, 6, @InvDelete);
  Btn(Inv, 'Favori', 704, 6, @InvFav);
  Btn(Inv, 'Doublons', 260, 36, @DuplicatesClick);
  Btn(Inv, 'Recalibrage', 408, 36, @RecalClick);
  Btn(Inv, 'Exporter JSON', 556, 36, @ExportJsonClick);
  Btn(Inv, 'Importer JSON', 704, 36, @ImportJsonClick);
  InvGrid := TStringGrid.Create(Self);
  InvGrid.Parent := Inv;
  InvGrid.Left := 8;
  InvGrid.Top := 72;
  InvGrid.Width := 980;
  InvGrid.Height := 520;
  InvGrid.Anchors := [akLeft, akTop, akRight, akBottom];
  InvGrid.ColCount := 6;
  InvGrid.RowCount := 2;
  InvGrid.FixedRows := 1;
  InvGrid.Options := InvGrid.Options + [goRowSelect, goColSizing, goThumbTracking];
  InvGrid.Cells[0, 0] := 'Nom';
  InvGrid.Cells[1, 0] := 'Emplacement';
  InvGrid.Cells[2, 0] := 'Marque / ensemble';
  InvGrid.Cells[3, 0] := 'Talent';
  InvGrid.Cells[4, 0] := 'Qté';
  InvGrid.Cells[5, 0] := 'Favori';
  InvGrid.OnDblClick := @InvEdit;

  Ref := TTabSheet.Create(Self);
  Ref.Caption := 'Référence';
  Ref.PageControl := Pages;
  RefKind := TComboBox.Create(Self);
  RefKind.Parent := Ref;
  RefKind.Left := 8;
  RefKind.Top := 8;
  RefKind.Width := 180;
  RefKind.Style := csDropDownList;
  RefKind.Items.Add('Armes');
  RefKind.Items.Add('Équipement');
  RefKind.Items.Add('Talents');
  RefKind.Items.Add('Marques');
  RefKind.Items.Add('Ensembles');
  RefKind.Items.Add('Compétences');
  RefKind.ItemIndex := 0;
  RefKind.OnChange := @RefSearchChange;
  RefSearch := TEdit.Create(Self);
  RefSearch.Parent := Ref;
  RefSearch.Left := 200;
  RefSearch.Top := 8;
  RefSearch.Width := 240;
  RefSearch.OnChange := @RefSearchChange;
  RefGrid := TStringGrid.Create(Self);
  RefGrid.Parent := Ref;
  RefGrid.Left := 8;
  RefGrid.Top := 40;
  RefGrid.Width := 620;
  RefGrid.Height := 540;
  RefGrid.Anchors := [akLeft, akTop, akBottom];
  RefGrid.ColCount := 3;
  RefGrid.FixedRows := 1;
  RefGrid.Options := RefGrid.Options + [goRowSelect, goColSizing];
  RefGrid.OnClick := @RefSelect;
  RefMemo := TMemo.Create(Self);
  RefMemo.Parent := Ref;
  RefMemo.Left := 640;
  RefMemo.Top := 40;
  RefMemo.Width := 360;
  RefMemo.Height := 540;
  RefMemo.Anchors := [akLeft, akTop, akRight, akBottom];
  RefMemo.ReadOnly := True;
  RefMemo.ScrollBars := ssVertical;

  Gen := TTabSheet.Create(Self);
  Gen.Caption := 'Générateur';
  Gen.PageControl := Pages;
  GenObjective := TComboBox.Create(Self);
  GenObjective.Parent := Gen;
  GenObjective.Left := 8;
  GenObjective.Top := 8;
  GenObjective.Width := 140;
  GenObjective.Style := csDropDownList;
  GenObjective.Items.CommaText := 'dps,tank,skill,hybrid';
  GenObjective.ItemIndex := 0;
  GenSource := TComboBox.Create(Self);
  GenSource.Parent := Gen;
  GenSource.Left := 156;
  GenSource.Top := 8;
  GenSource.Width := 180;
  GenSource.Style := csDropDownList;
  GenSource.Items.Add('Inventaire');
  GenSource.Items.Add('Base complète (cible)');
  GenSource.ItemIndex := 0;
  GenSet := TComboBox.Create(Self);
  GenSet.Parent := Gen;
  GenSet.Left := 344;
  GenSet.Top := 8;
  GenSet.Width := 200;
  GenBrand := TComboBox.Create(Self);
  GenBrand.Parent := Gen;
  GenBrand.Left := 552;
  GenBrand.Top := 8;
  GenBrand.Width := 200;
  GenWatch := TCheckBox.Create(Self);
  GenWatch.Parent := Gen;
  GenWatch.Left := 8;
  GenWatch.Top := 40;
  GenWatch.Caption := 'Montre SHD';
  GenWatch.Checked := True;
  GenGroup := TCheckBox.Create(Self);
  GenGroup.Parent := Gen;
  GenGroup.Left := 140;
  GenGroup.Top := 40;
  GenGroup.Caption := 'En groupe';
  GenMods := TCheckBox.Create(Self);
  GenMods.Parent := Gen;
  GenMods.Left := 260;
  GenMods.Top := 40;
  GenMods.Caption := 'Meilleurs mods d''arme';
  GenExGear := TCheckBox.Create(Self);
  GenExGear.Parent := Gen;
  GenExGear.Left := 460;
  GenExGear.Top := 40;
  GenExGear.Caption := 'Exotique armure';
  GenExWeap := TCheckBox.Create(Self);
  GenExWeap.Parent := Gen;
  GenExWeap.Left := 620;
  GenExWeap.Top := 40;
  GenExWeap.Caption := 'Exotique arme';
  Btn(Gen, 'Générer', 8, 70, @GenerateClick);
  Btn(Gen, 'Enregistrer', 156, 70, @SaveResultClick);
  GenList := TListBox.Create(Self);
  GenList.Parent := Gen;
  GenList.Left := 8;
  GenList.Top := 108;
  GenList.Width := 300;
  GenList.Height := 470;
  GenList.Anchors := [akLeft, akTop, akBottom];
  GenList.OnClick := @GenListClick;
  GenMemo := TMemo.Create(Self);
  GenMemo.Parent := Gen;
  GenMemo.Left := 316;
  GenMemo.Top := 108;
  GenMemo.Width := 680;
  GenMemo.Height := 470;
  GenMemo.Anchors := [akLeft, akTop, akRight, akBottom];
  GenMemo.ReadOnly := True;
  GenMemo.ScrollBars := ssVertical;

  Saved := TTabSheet.Create(Self);
  Saved.Caption := 'Builds';
  Saved.PageControl := Pages;
  SavedGrid := TStringGrid.Create(Self);
  SavedGrid.Parent := Saved;
  SavedGrid.Align := alClient;
  SavedGrid.ColCount := 4;
  SavedGrid.FixedRows := 1;
  SavedGrid.Options := SavedGrid.Options + [goRowSelect, goColSizing];
  SavedGrid.Cells[0, 0] := 'Nom';
  SavedGrid.Cells[1, 0] := 'Objectif';
  SavedGrid.Cells[2, 0] := 'Score';
  SavedGrid.Cells[3, 0] := 'Id';

  Cmp := TTabSheet.Create(Self);
  Cmp.Caption := 'Comparaison';
  Cmp.PageControl := Pages;
  CmpA := TComboBox.Create(Self);
  CmpA.Parent := Cmp;
  CmpA.Left := 8;
  CmpA.Top := 8;
  CmpA.Width := 280;
  CmpB := TComboBox.Create(Self);
  CmpB.Parent := Cmp;
  CmpB.Left := 300;
  CmpB.Top := 8;
  CmpB.Width := 280;
  Btn(Cmp, 'Comparer', 600, 6, @CompareClick);
  CmpMemo := TMemo.Create(Self);
  CmpMemo.Parent := Cmp;
  CmpMemo.Left := 8;
  CmpMemo.Top := 44;
  CmpMemo.Width := 980;
  CmpMemo.Height := 540;
  CmpMemo.Anchors := [akLeft, akTop, akRight, akBottom];
  CmpMemo.ReadOnly := True;
  CmpMemo.ScrollBars := ssVertical;
  B := nil;
end;

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  Caption := 'Division 2 — gestionnaire d''équipement';
  Width := 1100;
  Height := 760;
  Position := poScreenCenter;
  Dark := True;
  Cfg := TAppConfig.Create;
  Cfg.LoadFromFile(DefaultConfigPath);
  if Cfg.DataRoot = '' then
    Cfg.DataRoot := DetectDataRoot(ExtractFilePath(ParamStr(0)));
  BuildMenu;
  BuildPages;
  Status := TStatusBar.Create(Self);
  Status.Parent := Self;
  Status.SimplePanel := True;
  ApplyLook;
  ConnectOrWizard;
end;

procedure TfrmMain.FormDestroy(Sender: TObject);
begin
  Cat.Free;
  Session.Free;
  Cfg.Free;
end;

procedure TfrmMain.ConnectOrWizard;
begin
  if (Cfg.DatabasePath = '') or (not FileExists(Cfg.FileName)) then
    if not RunSetupWizard(Cfg) then
    begin
      SetStatus('Non connecté.');
      Exit;
    end;
  FreeAndNil(Session);
  Session := TDbSession.Create(Cfg);
  try
    Session.Connect;
    ApplyMigrations(Session);
    ReloadAll;
  except
    on E: Exception do
    begin
      SetStatus(E.Message);
      if RunSetupWizard(Cfg) then
      begin
        FreeAndNil(Session);
        Session := TDbSession.Create(Cfg);
        Session.Connect;
        ReloadAll;
      end;
    end;
  end;
end;

procedure TfrmMain.ReloadAll;
var
  I: Integer;
begin
  FreeAndNil(Cat);
  Cat := LoadCatalog(Session);
  Inventory := LoadInventory(Session, Cat);
  GenSet.Items.Clear;
  GenSet.Items.Add('');
  GenBrand.Items.Clear;
  GenBrand.Items.Add('');
  if Cat <> nil then
  begin
    { filled below after controls exist }
  end;
  RefreshHome;
  RefreshInventory;
  RefreshReference;
  RefreshSaved;
  SetStatus('Connecté — ' + IntToStr(Length(Cat.Gear)) + ' pièces de référence, ' +
    IntToStr(Length(Inventory)) + ' objets possédés.');
  if Cat <> nil then
  begin
    GenSet.Items.Clear;
    GenBrand.Items.Clear;
    GenSet.Items.Add('(aucun ensemble requis)');
    GenBrand.Items.Add('(aucune marque requise)');
    for I := 0 to High(Cat.Sets) do
      GenSet.Items.AddObject(Cat.Sets[I].Name, TObject(PtrInt(I)));
    for I := 0 to High(Cat.Brands) do
      GenBrand.Items.AddObject(Cat.Brands[I].Name, TObject(PtrInt(I)));
    GenSet.ItemIndex := 0;
    GenBrand.ItemIndex := 0;
  end;
  ApplyLook;
end;

procedure TfrmMain.RefreshHome;
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.Add('Gestionnaire d''équipement pour Tom Clancy''s The Division 2.');
    Lines.Add('Projet non officiel. Le contenu de jeu appartient à Ubisoft et Massive Entertainment.');
    Lines.Add('');
    if Cat = nil then
      Lines.Add('Base non chargée.')
    else
    begin
      Lines.Add(Cat.SourceNote);
      Lines.Add('Armes : ' + IntToStr(Length(Cat.Weapons)));
      Lines.Add('Pièces : ' + IntToStr(Length(Cat.Gear)));
      Lines.Add('Marques : ' + IntToStr(Length(Cat.Brands)));
      Lines.Add('Ensembles : ' + IntToStr(Length(Cat.Sets)));
      Lines.Add('Talents : ' + IntToStr(Length(Cat.Talents)));
      Lines.Add('Inventaire : ' + IntToStr(Length(Inventory)) + ' exemplaires.');
      Lines.Add('');
      Lines.Add('Les bonus de marque et d''ensemble viennent des données. Les talents utilisent un profil moyen (voir docs/MOTEUR.md).');
    end;
    HomeInfo.Lines.Assign(Lines);
  finally
    Lines.Free;
  end;
end;

function TfrmMain.SelectedInventory: Integer;
var
  Shown, I: Integer;
  Needle: string;
begin
  Result := -1;
  if (InvGrid = nil) or (InvGrid.Row < 1) then
    Exit;
  Shown := 0;
  Needle := LowerCase(Trim(InvSearch.Text));
  for I := 0 to High(Inventory) do
  begin
    if (Needle <> '') and (Pos(Needle, LowerCase(Inventory[I].Name)) = 0) and
       (Pos(Needle, LowerCase(Inventory[I].Talent)) = 0) then
      Continue;
    Inc(Shown);
    if Shown = InvGrid.Row then
      Exit(I);
  end;
end;

procedure TfrmMain.RefreshInventory;
var
  I, Row: Integer;
  Needle, Group: string;
begin
  Needle := LowerCase(Trim(InvSearch.Text));
  InvGrid.RowCount := 2;
  Row := 1;
  for I := 0 to High(Inventory) do
  begin
    if (Needle <> '') and (Pos(Needle, LowerCase(Inventory[I].Name)) = 0) and
       (Pos(Needle, LowerCase(Inventory[I].Talent)) = 0) and
       (Pos(Needle, LowerCase(Inventory[I].BrandName)) = 0) then
      Continue;
    if InvGrid.RowCount < Row + 1 then
      InvGrid.RowCount := Row + 1;
    InvGrid.Cells[0, Row] := Inventory[I].Name;
    if Inventory[I].Kind = 'weapon' then
      InvGrid.Cells[1, Row] := FrClass(Inventory[I].WeaponClass)
    else
      InvGrid.Cells[1, Row] := FrSlot(Inventory[I].Slot);
    Group := Inventory[I].BrandName;
    if Inventory[I].SetName <> '' then
      Group := Inventory[I].SetName;
    InvGrid.Cells[2, Row] := Group;
    InvGrid.Cells[3, Row] := Inventory[I].Talent;
    InvGrid.Cells[4, Row] := IntToStr(Inventory[I].Quantity);
    if Inventory[I].Favourite then
      InvGrid.Cells[5, Row] := 'oui'
    else
      InvGrid.Cells[5, Row] := '';
    Inc(Row);
  end;
  if Row = 1 then
  begin
    InvGrid.RowCount := 2;
    InvGrid.Cells[0, 1] := '';
  end
  else
    InvGrid.RowCount := Row;
end;

procedure TfrmMain.RefreshReference;
var
  I, Row: Integer;
  Needle: string;
begin
  if (Cat = nil) or (RefGrid = nil) then
    Exit;
  Needle := LowerCase(Trim(RefSearch.Text));
  RefGrid.RowCount := 2;
  RefGrid.Cells[0, 0] := 'Nom';
  RefGrid.Cells[1, 0] := 'Détail';
  RefGrid.Cells[2, 0] := 'Id';
  Row := 1;
  case RefKind.ItemIndex of
    0:
      for I := 0 to High(Cat.Weapons) do
      begin
        if (Needle <> '') and (Pos(Needle, LowerCase(Cat.Weapons[I].Name)) = 0) then
          Continue;
        if RefGrid.RowCount <= Row then
          RefGrid.RowCount := Row + 1;
        RefGrid.Cells[0, Row] := Cat.Weapons[I].Name;
        RefGrid.Cells[1, Row] := FrClass(Cat.Weapons[I].WeaponClass);
        RefGrid.Cells[2, Row] := Cat.Weapons[I].RefId;
        Inc(Row);
      end;
    1:
      for I := 0 to High(Cat.Gear) do
      begin
        if (Needle <> '') and (Pos(Needle, LowerCase(Cat.Gear[I].Name)) = 0) then
          Continue;
        if RefGrid.RowCount <= Row then
          RefGrid.RowCount := Row + 1;
        RefGrid.Cells[0, Row] := Cat.Gear[I].Name;
        RefGrid.Cells[1, Row] := FrSlot(Cat.Gear[I].Slot);
        RefGrid.Cells[2, Row] := Cat.Gear[I].RefId;
        Inc(Row);
      end;
    2:
      for I := 0 to High(Cat.Talents) do
      begin
        if (Needle <> '') and (Pos(Needle, LowerCase(Cat.Talents[I].Name)) = 0) then
          Continue;
        if RefGrid.RowCount <= Row then
          RefGrid.RowCount := Row + 1;
        RefGrid.Cells[0, Row] := Cat.Talents[I].Name;
        RefGrid.Cells[1, Row] := Cat.Talents[I].Kind;
        RefGrid.Cells[2, Row] := Cat.Talents[I].Id;
        Inc(Row);
      end;
    3:
      for I := 0 to High(Cat.Brands) do
      begin
        if (Needle <> '') and (Pos(Needle, LowerCase(Cat.Brands[I].Name)) = 0) then
          Continue;
        if RefGrid.RowCount <= Row then
          RefGrid.RowCount := Row + 1;
        RefGrid.Cells[0, Row] := Cat.Brands[I].Name;
        RefGrid.Cells[1, Row] := Cat.Brands[I].DefaultCore;
        RefGrid.Cells[2, Row] := Cat.Brands[I].Id;
        Inc(Row);
      end;
    4:
      for I := 0 to High(Cat.Sets) do
      begin
        if (Needle <> '') and (Pos(Needle, LowerCase(Cat.Sets[I].Name)) = 0) then
          Continue;
        if RefGrid.RowCount <= Row then
          RefGrid.RowCount := Row + 1;
        RefGrid.Cells[0, Row] := Cat.Sets[I].Name;
        RefGrid.Cells[1, Row] := Cat.Sets[I].Talent4;
        RefGrid.Cells[2, Row] := Cat.Sets[I].Id;
        Inc(Row);
      end;
    5:
      for I := 0 to High(Cat.Skills) do
      begin
        if (Needle <> '') and (Pos(Needle, LowerCase(Cat.Skills[I].Name)) = 0) then
          Continue;
        if RefGrid.RowCount <= Row then
          RefGrid.RowCount := Row + 1;
        RefGrid.Cells[0, Row] := Cat.Skills[I].Name;
        RefGrid.Cells[1, Row] := Cat.Skills[I].Family;
        RefGrid.Cells[2, Row] := Cat.Skills[I].Id;
        Inc(Row);
      end;
  end;
  if Row = 1 then
    RefGrid.RowCount := 2
  else
    RefGrid.RowCount := Row;
end;

procedure TfrmMain.RefreshSaved;
var
  Rows: TBuildList;
  I: Integer;
begin
  CmpA.Items.Clear;
  CmpB.Items.Clear;
  if Session = nil then
    Exit;
  Rows := ListBuilds(Session);
  SavedGrid.RowCount := Length(Rows) + 1;
  if SavedGrid.RowCount < 2 then
    SavedGrid.RowCount := 2;
  for I := 0 to High(Rows) do
  begin
    SavedGrid.Cells[0, I + 1] := Rows[I].Name;
    SavedGrid.Cells[1, I + 1] := Rows[I].Objective;
    SavedGrid.Cells[2, I + 1] := FormatFloat('0.00', Rows[I].Score);
    SavedGrid.Cells[3, I + 1] := IntToStr(Rows[I].Id);
    CmpA.Items.AddObject(Rows[I].Name, TObject(PtrInt(Rows[I].Id)));
    CmpB.Items.AddObject(Rows[I].Name, TObject(PtrInt(Rows[I].Id)));
  end;
end;

procedure TfrmMain.InvSearchChange(Sender: TObject);
begin
  RefreshInventory;
end;

procedure TfrmMain.RefSearchChange(Sender: TObject);
begin
  RefreshReference;
end;

procedure TfrmMain.RefSelect(Sender: TObject);
var
  Id: string;
  Info: TTalentInfo;
  I: Integer;
begin
  if (RefGrid.Row < 1) or (Cat = nil) then
    Exit;
  Id := RefGrid.Cells[2, RefGrid.Row];
  RefMemo.Clear;
  RefMemo.Lines.Add(RefGrid.Cells[0, RefGrid.Row]);
  if RefKind.ItemIndex = 2 then
  begin
    Info := Cat.TalentByName(RefGrid.Cells[0, RefGrid.Row]);
    RefMemo.Lines.Add('');
    RefMemo.Lines.Add(Info.DescriptionFr);
    RefMemo.Lines.Add('');
    RefMemo.Lines.Add(Info.DescriptionEn);
  end
  else if RefKind.ItemIndex = 0 then
  begin
    I := Cat.FindWeapon(Id);
    if I >= 0 then
      RefMemo.Lines.Add(Format('Dégâts %.0f, cadence %.0f, chargeur %.0f, rechargement %.2f s, tête %.0f %%.',
        [Cat.Weapons[I].BaseDamage, Cat.Weapons[I].Rpm, Cat.Weapons[I].Mag,
         Cat.Weapons[I].ReloadTime, Cat.Weapons[I].BaseHsd]));
  end;
end;

procedure TfrmMain.InvAdd(Sender: TObject);
var
  It: TItem;
begin
  if Cat = nil then
    Exit;
  It := EmptyItem;
  It.Quantity := 1;
  if not EditOwnedItem(Cat, It, True) then
    Exit;
  It.Uid := 0;
  SaveOwned(Session, It);
  Inventory := LoadInventory(Session, Cat);
  RefreshInventory;
  RefreshHome;
end;

procedure TfrmMain.InvEdit(Sender: TObject);
var
  Idx: Integer;
  It: TItem;
begin
  Idx := SelectedInventory;
  if Idx < 0 then
    Exit;
  It := Inventory[Idx];
  if not EditOwnedItem(Cat, It, False) then
    Exit;
  SaveOwned(Session, It);
  Inventory := LoadInventory(Session, Cat);
  RefreshInventory;
end;

procedure TfrmMain.InvDelete(Sender: TObject);
var
  Idx: Integer;
begin
  Idx := SelectedInventory;
  if Idx < 0 then
    Exit;
  if MessageDlg('Supprimer cet exemplaire ?', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  DeleteOwned(Session, Inventory[Idx].Uid);
  Inventory := LoadInventory(Session, Cat);
  RefreshInventory;
end;

procedure TfrmMain.InvFav(Sender: TObject);
var
  Idx: Integer;
  It: TItem;
begin
  Idx := SelectedInventory;
  if Idx < 0 then
    Exit;
  It := Inventory[Idx];
  It.Favourite := not It.Favourite;
  SaveOwned(Session, It);
  Inventory := LoadInventory(Session, Cat);
  RefreshInventory;
end;

procedure TfrmMain.GenerateClick(Sender: TObject);
var
  Req: TBuildRequest;
  Pool: TItemArray;
  I: Integer;
begin
  if Cat = nil then
    Exit;
  Screen.Cursor := crHourGlass;
  try
    Req := DefaultRequest;
    case GenObjective.ItemIndex of
      1: Req.Objective := 'tank';
      2: Req.Objective := 'skill';
      3: Req.Objective := 'hybrid';
    else
      Req.Objective := 'dps';
    end;
    Req.UseWatch := GenWatch.Checked;
    Req.InGroup := GenGroup.Checked;
    Req.UseBestWeaponMods := GenMods.Checked;
    Req.RequireExoticGear := GenExGear.Checked;
    Req.RequireExoticWeapon := GenExWeap.Checked;
    if GenSet.ItemIndex > 0 then
      Req.RequireSetId := Cat.Sets[PtrInt(GenSet.Items.Objects[GenSet.ItemIndex])].Id;
    if GenBrand.ItemIndex > 0 then
    begin
      Req.RequireBrandId := Cat.Brands[PtrInt(GenBrand.Items.Objects[GenBrand.ItemIndex])].Id;
      Req.RequireBrandPieces := 1;
    end;
    if GenSource.ItemIndex = 1 then
      Pool := BuildTargetPool(Cat, Req)
    else
      Pool := Inventory;
    LastResults := Optimize(Cat, Pool, Req, 5, nil);
    GenList.Clear;
    GenMemo.Clear;
    for I := 0 to High(LastResults) do
      GenList.Items.Add(Format('%.1f  —  %s', [LastResults[I].Score.Total,
        LastResults[I].Loadout.Slots[GS_CHEST].Name]));
    if Length(LastResults) > 0 then
    begin
      GenList.ItemIndex := 0;
      for I := 0 to High(LastResults[0].Score.Lines) do
        GenMemo.Lines.Add(LastResults[0].Score.Lines[I]);
    end
    else
      GenMemo.Lines.Add('Aucun build ne respecte les contraintes.');
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TfrmMain.GenListClick(Sender: TObject);
var
  I, Idx: Integer;
begin
  Idx := GenList.ItemIndex;
  if (Idx < 0) or (Idx > High(LastResults)) then
    Exit;
  GenMemo.Clear;
  for I := 0 to High(LastResults[Idx].Score.Lines) do
    GenMemo.Lines.Add(LastResults[Idx].Score.Lines[I]);
end;

procedure TfrmMain.SaveResultClick(Sender: TObject);
var
  BuildName: string;
  Req: TBuildRequest;
begin
  if (Length(LastResults) = 0) or (GenList.ItemIndex < 0) then
    Exit;
  BuildName := InputBox('Enregistrer le build', 'Nom', 'Build ' + GenObjective.Text);
  if Trim(BuildName) = '' then
    Exit;
  Req := DefaultRequest;
  case GenObjective.ItemIndex of
    1: Req.Objective := 'tank';
    2: Req.Objective := 'skill';
    3: Req.Objective := 'hybrid';
  else
    Req.Objective := 'dps';
  end;
  Req.UseWatch := GenWatch.Checked;
  Req.InGroup := GenGroup.Checked;
  if GenSource.ItemIndex = 1 then
    Req.Objective := Req.Objective;
  SaveBuild(Session, BuildName, LastResults[GenList.ItemIndex].Loadout,
    LastResults[GenList.ItemIndex].Score, Req);
  RefreshSaved;
  ShowMessage('Build enregistré.');
end;

procedure TfrmMain.DuplicatesClick(Sender: TObject);
var
  Found: TDominanceArray;
  I: Integer;
  Msg: string;
begin
  Found := FindDominated(Inventory);
  if Length(Found) = 0 then
  begin
    ShowMessage('Aucun exemplaire strictement inférieur à un autre.');
    Exit;
  end;
  Msg := '';
  for I := 0 to High(Found) do
    Msg := Msg + Format('Exemplaire %d est inférieur à %d. %s%s',
      [Found[I].WorseUid, Found[I].BetterUid, Found[I].Reason, LineEnding]);
  ShowMessage(Msg);
end;

procedure TfrmMain.RecalClick(Sender: TObject);
var
  Idx: Integer;
  Req: TBuildRequest;
  Recal: TRecalHint;
begin
  Idx := SelectedInventory;
  if Idx < 0 then
    Exit;
  Req := DefaultRequest;
  Recal := SuggestRecal(Inventory[Idx], Cat, Req);
  ShowMessage(Recal.Note);
end;

procedure TfrmMain.ExportJsonClick(Sender: TObject);
var
  Dlg: TSaveDialog;
begin
  Dlg := TSaveDialog.Create(Self);
  try
    Dlg.Filter := 'JSON|*.json';
    Dlg.FileName := 'inventaire.json';
    if Dlg.Execute then
    begin
      with TStringList.Create do
      try
        Text := InventoryToJson(Inventory);
        SaveToFile(Dlg.FileName);
      finally
        Free;
      end;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TfrmMain.ImportJsonClick(Sender: TObject);
var
  Dlg: TOpenDialog;
  FileText: TStringList;
  Items: TItemArray;
  I: Integer;
begin
  Dlg := TOpenDialog.Create(Self);
  try
    Dlg.Filter := 'JSON|*.json';
    if not Dlg.Execute then
      Exit;
    FileText := TStringList.Create;
    try
      FileText.LoadFromFile(Dlg.FileName);
      Items := InventoryFromJson(FileText.Text, Cat);
    finally
      FileText.Free;
    end;
    for I := 0 to High(Items) do
    begin
      Items[I].Uid := 0;
      SaveOwned(Session, Items[I]);
    end;
    Inventory := LoadInventory(Session, Cat);
    RefreshInventory;
    ShowMessage(IntToStr(Length(Items)) + ' objets importés.');
  finally
    Dlg.Free;
  end;
end;

procedure TfrmMain.BackupClick(Sender: TObject);
var
  Dlg: TSaveDialog;
  Gbak, Cmd: string;
  Proc: TProcess;
begin
  Dlg := TSaveDialog.Create(Self);
  try
    Dlg.Filter := 'Sauvegarde Firebird|*.fbk';
    Dlg.FileName := 'division2.fbk';
    if not Dlg.Execute then
      Exit;
    Gbak := Cfg.GbakPath;
    if Gbak = '' then
      Gbak := 'gbak';
    Proc := TProcess.Create(nil);
    try
      Proc.Executable := Gbak;
      Proc.Parameters.Add('-b');
      Proc.Parameters.Add('-user');
      Proc.Parameters.Add(Cfg.UserName);
      Proc.Parameters.Add('-password');
      Proc.Parameters.Add(Cfg.Password);
      Proc.Parameters.Add(Cfg.Host + '/' + IntToStr(Cfg.Port) + ':' + Cfg.DatabasePath);
      Proc.Parameters.Add(Dlg.FileName);
      Proc.Options := [poWaitOnExit, poUsePipes];
      Proc.Execute;
      if Proc.ExitCode = 0 then
        ShowMessage('Sauvegarde écrite : ' + Dlg.FileName)
      else
        ShowMessage('gbak a retourné le code ' + IntToStr(Proc.ExitCode) +
          '. Vérifiez le chemin de gbak dans division2.ini (paths/gbak).');
    finally
      Proc.Free;
    end;
  finally
    Dlg.Free;
  end;
  Cmd := '';
end;

procedure TfrmMain.ReloadRefClick(Sender: TObject);
begin
  if Session = nil then
    Exit;
  ReloadReference(Session);
  ReloadAll;
  ShowMessage('Données de référence rechargées.');
end;

procedure TfrmMain.WizardClick(Sender: TObject);
begin
  if RunSetupWizard(Cfg) then
  begin
    FreeAndNil(Session);
    Session := TDbSession.Create(Cfg);
    Session.Connect;
    ReloadAll;
  end;
end;

procedure TfrmMain.CompareClick(Sender: TObject);
var
  IdA, IdB: Integer;
  LA, LB: TLoadout;
  SA, SB: TScore;
  RA, RB: TBuildRequest;
  NA, NB, SumA, SumB: string;
begin
  if (CmpA.ItemIndex < 0) or (CmpB.ItemIndex < 0) then
    Exit;
  IdA := PtrInt(CmpA.Items.Objects[CmpA.ItemIndex]);
  IdB := PtrInt(CmpB.Items.Objects[CmpB.ItemIndex]);
  LoadBuild(Session, Cat, IdA, LA, SA, RA, NA, SumA);
  LoadBuild(Session, Cat, IdB, LB, SB, RB, NB, SumB);
  CmpMemo.Lines.Clear;
  CmpMemo.Lines.Add(NA + '  —  score ' + FormatFloat('0.00', SA.Total));
  CmpMemo.Lines.Add(SumA);
  CmpMemo.Lines.Add('');
  CmpMemo.Lines.Add(NB + '  —  score ' + FormatFloat('0.00', SB.Total));
  CmpMemo.Lines.Add(SumB);
end;

procedure TfrmMain.ToggleTheme(Sender: TObject);
begin
  Dark := not Dark;
  Cfg.Theme := BoolToStr(Dark, 'dark', 'light');
  Cfg.SaveToFile;
  ApplyLook;
end;

procedure TfrmMain.AboutClick(Sender: TObject);
begin
  ShowMessage('Gestionnaire d''équipement The Division 2.' + LineEnding +
    'Données : div2hub/game-data (CC BY 4.0), snapshot du 27 novembre 2026.' + LineEnding +
    'Non affilié à Ubisoft.');
end;

end.
