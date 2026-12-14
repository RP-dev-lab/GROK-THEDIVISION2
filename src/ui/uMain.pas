unit uMain;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls,
  ComCtrls, Grids, Menus, uConfig, uDatabase, uCatalog, uModels, uOptimizer;

type
  TfrmMain = class(TForm)
    Pages: TPageControl;
    tsHome: TTabSheet;
    HomeInfo: TMemo;
    tsInv: TTabSheet;
    pnlInv: TPanel;
    InvSearch: TEdit;
    btnInvAdd: TButton;
    btnInvEdit: TButton;
    btnInvDelete: TButton;
    btnInvFav: TButton;
    btnDuplicates: TButton;
    btnRecal: TButton;
    btnExport: TButton;
    btnImport: TButton;
    InvGrid: TStringGrid;
    tsRef: TTabSheet;
    pnlRef: TPanel;
    pnlRefTop: TPanel;
    RefKind: TComboBox;
    RefSearch: TEdit;
    RefGrid: TStringGrid;
    RefMemo: TMemo;
    tsGen: TTabSheet;
    pnlGen: TPanel;
    GenObjective: TComboBox;
    GenSource: TComboBox;
    GenSet: TComboBox;
    GenBrand: TComboBox;
    GenWatch: TCheckBox;
    GenGroup: TCheckBox;
    GenMods: TCheckBox;
    GenExGear: TCheckBox;
    GenExWeap: TCheckBox;
    btnGenerate: TButton;
    btnSaveBuild: TButton;
    pnlGenList: TPanel;
    GenList: TListBox;
    GenMemo: TMemo;
    tsSaved: TTabSheet;
    SavedGrid: TStringGrid;
    tsCompare: TTabSheet;
    pnlCompare: TPanel;
    CmpA: TComboBox;
    CmpB: TComboBox;
    btnCompare: TButton;
    CmpMemo: TMemo;
    Status: TStatusBar;
    MainMenu1: TMainMenu;
    miFile: TMenuItem;
    miConnect: TMenuItem;
    miQuit: TMenuItem;
    miTools: TMenuItem;
    miBackup: TMenuItem;
    miReload: TMenuItem;
    miTheme: TMenuItem;
    miLang: TMenuItem;
    miLangFr: TMenuItem;
    miLangEn: TMenuItem;
    miHelp: TMenuItem;
    miAbout: TMenuItem;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure QuitClick(Sender: TObject);
    procedure InvSearchChange(Sender: TObject);
    procedure InvAdd(Sender: TObject);
    procedure InvEdit(Sender: TObject);
    procedure InvDelete(Sender: TObject);
    procedure InvFav(Sender: TObject);
    procedure DuplicatesClick(Sender: TObject);
    procedure RecalClick(Sender: TObject);
    procedure ExportJsonClick(Sender: TObject);
    procedure ImportJsonClick(Sender: TObject);
    procedure RefSearchChange(Sender: TObject);
    procedure RefSelect(Sender: TObject);
    procedure GenerateClick(Sender: TObject);
    procedure GenListClick(Sender: TObject);
    procedure SaveResultClick(Sender: TObject);
    procedure CompareClick(Sender: TObject);
    procedure BackupClick(Sender: TObject);
    procedure ReloadRefClick(Sender: TObject);
    procedure WizardClick(Sender: TObject);
    procedure ToggleTheme(Sender: TObject);
    procedure LangClick(Sender: TObject);
    procedure AboutClick(Sender: TObject);
  private
    Cfg: TAppConfig;
    Session: TDbSession;
    Cat: TCatalog;
    Inventory: TItemArray;
    Dark: Boolean;
    LastResults: TOptResultArray;
    FLastReq: TBuildRequest;
    procedure ConnectOrWizard;
    procedure ReloadAll;
    procedure SetStatus(const Msg: string);
    procedure SetupGrids;
    procedure RefreshHome;
    procedure RefreshInventory;
    procedure RefreshReference;
    procedure RefreshSaved;
    procedure ApplyLook;
    procedure ApplyLanguage(const Code: string);
    procedure FillConstraints;
    procedure RescoreOpen;
    function SelectedInventory: Integer;
  end;

var
  frmMain: TfrmMain;

implementation

uses
  uTheme, uWizard, uItemEdit, uTextDlg, uMigrate, uRepo, uAnalysis,
  uExchange, uScoring, Process;

{$R *.lfm}

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  Dark := False;
  SetupGrids;
  Cfg := TAppConfig.Create;
  Cfg.LoadFromFile(DefaultConfigPath);
  if Cfg.DataRoot = '' then
    Cfg.DataRoot := DetectDataRoot(ExtractFilePath(ParamStr(0)));
  if SameText(Cfg.Theme, 'dark') then
    Dark := True;
  ApplyLook;
  ConnectOrWizard;
end;

procedure TfrmMain.SetupGrids;
begin
  InvGrid.Cells[0, 0] := 'Nom';
  InvGrid.Cells[1, 0] := 'Emplacement';
  InvGrid.Cells[2, 0] := 'Marque / ensemble';
  InvGrid.Cells[3, 0] := 'Talent';
  InvGrid.Cells[4, 0] := 'Qté';
  InvGrid.Cells[5, 0] := 'Favori';
  RefGrid.Cells[0, 0] := 'Nom';
  RefGrid.Cells[1, 0] := 'Détail';
  RefGrid.Cells[2, 0] := 'Id';
  SavedGrid.Cells[0, 0] := 'Nom';
  SavedGrid.Cells[1, 0] := 'Objectif';
  SavedGrid.Cells[2, 0] := 'Score';
  SavedGrid.Cells[3, 0] := 'Id';
end;

procedure TfrmMain.QuitClick(Sender: TObject);
begin
  Close;
end;

procedure TfrmMain.SetStatus(const Msg: string);
begin
  Status.SimpleText := Msg;
end;

procedure TfrmMain.ApplyLook;
begin
  ApplyTheme(Self, Dark);
  miTheme.Checked := Dark;
  if Cfg <> nil then
  begin
    miLangEn.Checked := SameText(Cfg.Language, 'en');
    miLangFr.Checked := not miLangEn.Checked;
  end;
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
      SetStatus(DbErrorText(E));
      if RunSetupWizard(Cfg) then
      begin
        try
          FreeAndNil(Session);
          Session := TDbSession.Create(Cfg);
          Session.Connect;
          ReloadAll;
        except
          on E2: Exception do
            SetStatus(DbErrorText(E2));
        end;
      end;
    end;
  end;
end;

procedure TfrmMain.ReloadAll;
begin
  FreeAndNil(Cat);
  Cat := LoadCatalog(Session);
  if Cat <> nil then
    Cat.Lang := Cfg.Language;
  Inventory := LoadInventory(Session, Cat);
  RefreshHome;
  RefreshInventory;
  RefreshReference;
  RefreshSaved;
  SetStatus('Connecté — ' + IntToStr(Length(Cat.Gear)) + ' pièces de référence, ' +
    IntToStr(Length(Inventory)) + ' objets possédés.');
  FillConstraints;
  ApplyLook;
end;

procedure TfrmMain.FillConstraints;
var
  I, KeepSet, KeepBrand: Integer;
  SetId, BrandId: string;
begin
  SetId := '';
  BrandId := '';
  KeepSet := 0;
  KeepBrand := 0;
  if (Cat <> nil) and (GenSet.ItemIndex > 0) then
    SetId := Cat.Sets[PtrInt(GenSet.Items.Objects[GenSet.ItemIndex])].Id;
  if (Cat <> nil) and (GenBrand.ItemIndex > 0) then
    BrandId := Cat.Brands[PtrInt(GenBrand.Items.Objects[GenBrand.ItemIndex])].Id;
  GenSet.Items.Clear;
  GenBrand.Items.Clear;
  GenSet.Items.Add('(aucun ensemble requis)');
  GenBrand.Items.Add('(aucune marque requise)');
  if Cat = nil then
  begin
    GenSet.ItemIndex := 0;
    GenBrand.ItemIndex := 0;
    Exit;
  end;
  for I := 0 to High(Cat.Sets) do
  begin
    GenSet.Items.AddObject(Cat.Localized(Cat.Sets[I].Name, Cat.Sets[I].NameFr),
      TObject(PtrInt(I)));
    if (SetId <> '') and (Cat.Sets[I].Id = SetId) then
      KeepSet := GenSet.Items.Count - 1;
  end;
  for I := 0 to High(Cat.Brands) do
  begin
    GenBrand.Items.AddObject(Cat.Localized(Cat.Brands[I].Name, Cat.Brands[I].NameFr),
      TObject(PtrInt(I)));
    if (BrandId <> '') and (Cat.Brands[I].Id = BrandId) then
      KeepBrand := GenBrand.Items.Count - 1;
  end;
  GenSet.ItemIndex := KeepSet;
  GenBrand.ItemIndex := KeepBrand;
end;

procedure TfrmMain.RescoreOpen;
var
  I, Idx: Integer;
begin
  if Cat = nil then
    Exit;
  Idx := GenList.ItemIndex;
  for I := 0 to High(LastResults) do
    LastResults[I].Score := ScoreLoadout(LastResults[I].Loadout, Cat, FLastReq);
  GenList.Items.BeginUpdate;
  try
    GenList.Clear;
    for I := 0 to High(LastResults) do
      GenList.Items.Add(Format('%.1f  —  %s', [LastResults[I].Score.Total,
        Cat.Localized(LastResults[I].Loadout.Slots[GS_CHEST].Name,
          LastResults[I].Loadout.Slots[GS_CHEST].NameFr)]));
  finally
    GenList.Items.EndUpdate;
  end;
  if GenList.Count = 0 then
    Exit;
  if (Idx < 0) or (Idx >= GenList.Count) then
    Idx := 0;
  GenList.ItemIndex := Idx;
  GenListClick(nil);
end;

procedure TfrmMain.ApplyLanguage(const Code: string);
begin
  if Cfg = nil then
    Exit;
  Cfg.Language := LowerCase(Code);
  Cfg.SaveToFile;
  if Cat <> nil then
    Cat.Lang := Cfg.Language;
  FillConstraints;
  RefreshInventory;
  RefreshReference;
  RescoreOpen;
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

function InventoryVisible(Cat: TCatalog; const It: TItem; const Needle: string): Boolean;
var
  TalentFr: string;
begin
  if Needle = '' then
    Exit(True);
  TalentFr := '';
  if Cat <> nil then
    TalentFr := Cat.TalentByName(It.Talent).NameFr;
  Result := NameMatches(Needle, It.Name, It.NameFr) or
    NameMatches(Needle, It.Talent, TalentFr) or
    NameMatches(Needle, It.BrandName, It.BrandNameFr) or
    NameMatches(Needle, It.SetName, It.SetNameFr);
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
  Needle := Trim(InvSearch.Text);
  for I := 0 to High(Inventory) do
  begin
    if not InventoryVisible(Cat, Inventory[I], Needle) then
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
  if Cat = nil then
  begin
    InvGrid.RowCount := 2;
    InvGrid.Cells[0, 1] := '';
    Exit;
  end;
  Needle := Trim(InvSearch.Text);
  InvGrid.RowCount := 2;
  Row := 1;
  for I := 0 to High(Inventory) do
  begin
    if not InventoryVisible(Cat, Inventory[I], Needle) then
      Continue;
    if InvGrid.RowCount < Row + 1 then
      InvGrid.RowCount := Row + 1;
    InvGrid.Cells[0, Row] := Cat.Localized(Inventory[I].Name, Inventory[I].NameFr);
    if Inventory[I].Kind = 'weapon' then
      InvGrid.Cells[1, Row] := FrClass(Inventory[I].WeaponClass)
    else
      InvGrid.Cells[1, Row] := FrSlot(Inventory[I].Slot);
    Group := Cat.Localized(Inventory[I].BrandName, Inventory[I].BrandNameFr);
    if Inventory[I].SetName <> '' then
      Group := Cat.Localized(Inventory[I].SetName, Inventory[I].SetNameFr);
    InvGrid.Cells[2, Row] := Group;
    InvGrid.Cells[3, Row] := Cat.TalentCaption(Inventory[I].Talent);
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
  Needle := Trim(RefSearch.Text);
  RefGrid.RowCount := 2;
  RefGrid.Cells[0, 0] := 'Nom';
  RefGrid.Cells[1, 0] := 'Détail';
  RefGrid.Cells[2, 0] := 'Id';
  Row := 1;
  case RefKind.ItemIndex of
    0:
      for I := 0 to High(Cat.Weapons) do
      begin
        if not NameMatches(Needle, Cat.Weapons[I].Name, Cat.Weapons[I].NameFr) then
          Continue;
        if RefGrid.RowCount <= Row then
          RefGrid.RowCount := Row + 1;
        RefGrid.Cells[0, Row] := Cat.Localized(Cat.Weapons[I].Name, Cat.Weapons[I].NameFr);
        RefGrid.Cells[1, Row] := FrClass(Cat.Weapons[I].WeaponClass);
        RefGrid.Cells[2, Row] := Cat.Weapons[I].RefId;
        Inc(Row);
      end;
    1:
      for I := 0 to High(Cat.Gear) do
      begin
        if not NameMatches(Needle, Cat.Gear[I].Name, Cat.Gear[I].NameFr) and
           not NameMatches(Needle, Cat.Gear[I].BrandName, Cat.Gear[I].BrandNameFr) and
           not NameMatches(Needle, Cat.Gear[I].SetName, Cat.Gear[I].SetNameFr) then
          Continue;
        if RefGrid.RowCount <= Row then
          RefGrid.RowCount := Row + 1;
        RefGrid.Cells[0, Row] := Cat.Localized(Cat.Gear[I].Name, Cat.Gear[I].NameFr);
        RefGrid.Cells[1, Row] := FrSlot(Cat.Gear[I].Slot);
        RefGrid.Cells[2, Row] := Cat.Gear[I].RefId;
        Inc(Row);
      end;
    2:
      for I := 0 to High(Cat.Talents) do
      begin
        if not NameMatches(Needle, Cat.Talents[I].Name, Cat.Talents[I].NameFr) then
          Continue;
        if RefGrid.RowCount <= Row then
          RefGrid.RowCount := Row + 1;
        RefGrid.Cells[0, Row] := Cat.Localized(Cat.Talents[I].Name, Cat.Talents[I].NameFr);
        RefGrid.Cells[1, Row] := Cat.Talents[I].Kind;
        RefGrid.Cells[2, Row] := Cat.Talents[I].Id;
        Inc(Row);
      end;
    3:
      for I := 0 to High(Cat.Brands) do
      begin
        if not NameMatches(Needle, Cat.Brands[I].Name, Cat.Brands[I].NameFr) then
          Continue;
        if RefGrid.RowCount <= Row then
          RefGrid.RowCount := Row + 1;
        RefGrid.Cells[0, Row] := Cat.Localized(Cat.Brands[I].Name, Cat.Brands[I].NameFr);
        RefGrid.Cells[1, Row] := Cat.Brands[I].DefaultCore;
        RefGrid.Cells[2, Row] := Cat.Brands[I].Id;
        Inc(Row);
      end;
    4:
      for I := 0 to High(Cat.Sets) do
      begin
        if not NameMatches(Needle, Cat.Sets[I].Name, Cat.Sets[I].NameFr) then
          Continue;
        if RefGrid.RowCount <= Row then
          RefGrid.RowCount := Row + 1;
        RefGrid.Cells[0, Row] := Cat.Localized(Cat.Sets[I].Name, Cat.Sets[I].NameFr);
        RefGrid.Cells[1, Row] := Cat.TalentCaption(Cat.Sets[I].Talent4);
        RefGrid.Cells[2, Row] := Cat.Sets[I].Id;
        Inc(Row);
      end;
    5:
      for I := 0 to High(Cat.Skills) do
      begin
        if not NameMatches(Needle, Cat.Skills[I].Name, Cat.Skills[I].NameFr) then
          Continue;
        if RefGrid.RowCount <= Row then
          RefGrid.RowCount := Row + 1;
        RefGrid.Cells[0, Row] := Cat.Localized(Cat.Skills[I].Name, Cat.Skills[I].NameFr);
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
    Info := Default(TTalentInfo);
    for I := 0 to High(Cat.Talents) do
      if Cat.Talents[I].Id = Id then
        Info := Cat.Talents[I];
    RefMemo.Lines.Add('');
    if SameText(Cat.Lang, 'fr') and (Info.DescriptionLocFr <> '') then
      RefMemo.Lines.Add(Info.DescriptionLocFr)
    else
      RefMemo.Lines.Add(Info.DescriptionEn);
    if Info.DescriptionFr <> '' then
    begin
      RefMemo.Lines.Add('');
      RefMemo.Lines.Add(Info.DescriptionFr);
    end;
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
    FLastReq := Req;
    LastResults := Optimize(Cat, Pool, Req, 5, nil);
    GenList.Clear;
    GenMemo.Clear;
    for I := 0 to High(LastResults) do
      GenList.Items.Add(Format('%.1f  —  %s', [LastResults[I].Score.Total,
        Cat.Localized(LastResults[I].Loadout.Slots[GS_CHEST].Name,
          LastResults[I].Loadout.Slots[GS_CHEST].NameFr)]));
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
  ShowText('Doublons', Msg);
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
  ShowText('Recalibrage', Recal.Note);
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
  SA := ScoreLoadout(LA, Cat, RA);
  SB := ScoreLoadout(LB, Cat, RB);
  CmpMemo.Lines.Clear;
  CmpMemo.Lines.Add(NA + '  —  score ' + FormatFloat('0.00', SA.Total));
  for IdA := 0 to High(SA.Lines) do
    CmpMemo.Lines.Add(SA.Lines[IdA]);
  CmpMemo.Lines.Add('');
  CmpMemo.Lines.Add(NB + '  —  score ' + FormatFloat('0.00', SB.Total));
  for IdB := 0 to High(SB.Lines) do
    CmpMemo.Lines.Add(SB.Lines[IdB]);
end;

procedure TfrmMain.ToggleTheme(Sender: TObject);
begin
  Dark := not Dark;
  if Dark then
    Cfg.Theme := 'dark'
  else
    Cfg.Theme := 'standard';
  Cfg.SaveToFile;
  ApplyLook;
end;

procedure TfrmMain.LangClick(Sender: TObject);
begin
  if Sender = miLangEn then
    ApplyLanguage('en')
  else
    ApplyLanguage('fr');
end;

procedure TfrmMain.AboutClick(Sender: TObject);
begin
  ShowText('À propos',
    'Gestionnaire d''équipement The Division 2.' + LineEnding +
    'Données : div2hub/game-data (CC BY 4.0), snapshot du 27 novembre 2026.' + LineEnding +
    'Non affilié à Ubisoft.');
end;

end.
