unit uMain;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls,
  ComCtrls, Grids, Menus, LCLType, uConfig, uDatabase, uCatalog, uModels, uOptimizer,
  uBuildView;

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
    GenBrandPieces: TComboBox;
    GenSpec: TComboBox;
    btnOptions: TButton;
    btnRefine: TButton;
    btnLoadProfile: TButton;
    btnSaveProfile: TButton;
    lblOptions: TLabel;
    pnlSaved: TPanel;
    btnBuildView: TButton;
    btnBuildDelete: TButton;
    pnlGenList: TPanel;
    GenList: TListBox;
    btnExportImage: TButton;
    lblGenObjective: TLabel;
    lblGenSource: TLabel;
    lblGenSpec: TLabel;
    lblGenSet: TLabel;
    lblGenBrand: TLabel;
    lblGenResults: TLabel;
    GenTabs: TPageControl;
    tsGenView: TTabSheet;
    GenScroll: TScrollBox;
    tsGenText: TTabSheet;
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
    procedure ExportImageClick(Sender: TObject);
    procedure GenListDrawItem(Control: TWinControl; Index: Integer; ARect: TRect;
      State: TOwnerDrawState);
    procedure OptionsClick(Sender: TObject);
    procedure RefineClick(Sender: TObject);
    procedure LoadProfileClick(Sender: TObject);
    procedure SaveProfileClick(Sender: TObject);
    procedure SaveResultClick(Sender: TObject);
    procedure BuildViewClick(Sender: TObject);
    procedure BuildDeleteClick(Sender: TObject);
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
    FLastFromReference: Boolean;
    FLastPool: TItemArray;
    { Réglages avancés ; les champs de l'écran principal s'y ajoutent à la génération. }
    FOptions: TBuildRequest;
    FResultCount: Integer;
    { Fiche visuelle du build sélectionné (cartes d'équipement, totaux). }
    FView: TBuildView;
    procedure ShowNoBuild(const Lines: string);
    function BuildRequestFromScreen: TBuildRequest;
    procedure ShowOptionsSummary;
    function SelectedObjective: string;
    function SelectedBuildId: Integer;
    function RollText(const R: TRoll): string;
    procedure AddItemLine(Dest: TStrings; const SlotId: string; const It: TItem);
    procedure DescribeLoadout(Dest: TStrings; const L: TLoadout; const Sc: TScore);
    procedure ShowResult(Index: Integer);
    function ResultCaption(Index: Integer): string;
    procedure DescribeBonuses(Dest: TStrings; const OwnerKind, OwnerId: string);
    procedure OptimizeProgress(Pct: Integer; const Msg: string);
    function ItemCaption(Uid: Integer): string;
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
  uExchange, uScoring, Process, uTargetPool, uConstraints, uProfile, uGenOptions, uRefine;

{$R *.lfm}

function ObjectiveIndex(const Objective: string): Integer;
begin
  if Objective = 'tank' then Exit(1);
  if Objective = 'skill' then Exit(2);
  if Objective = 'hybrid' then Exit(3);
  if Objective = 'custom' then Exit(4);
  Result := 0;
end;

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  Dark := False;
  FOptions := DefaultRequest;
  FOptions.WDps := 1;
  FOptions.WTank := 1;
  FOptions.WSkill := 1;
  FOptions.WUtil := 0.2;
  FOptions.MinDifference := 1;
  FResultCount := 5;
  FView := TBuildView.Create(Self);
  FView.Parent := GenScroll;
  FView.Align := alTop;
  ShowNoBuild('Aucun build pour l''instant.' + LineEnding +
    'Choisissez un objectif et vos contraintes, puis cliquez sur « Générer ». ' +
    'Le build sélectionné à gauche s''affiche ici, pièce par pièce, avec ses totaux.');
  ShowOptionsSummary;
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

function TfrmMain.RollText(const R: TRoll): string;
begin
  Result := FormatFloat('#,##0.##', R.Value);
  if R.IsPercent then
    Result := Result + ' %';
  Result := '+' + Result + ' ' + Cat.StatCaption(R.StatId);
end;

procedure TfrmMain.AddItemLine(Dest: TStrings; const SlotId: string; const It: TItem);
var
  I: Integer;
  Line, Rolls, Group: string;
begin
  Line := FrSlot(SlotId) + ' : ' + Cat.Localized(It.Name, It.NameFr);
  if It.SetName <> '' then
    Group := Cat.Localized(It.SetName, It.SetNameFr)
  else
    Group := Cat.Localized(It.BrandName, It.BrandNameFr);
  if Group <> '' then
    Line := Line + '  [' + Group + ']';
  if It.IsExotic then
    Line := Line + '  (exotique)';
  Dest.Add(Line);
  Rolls := '';
  for I := 0 to High(It.Rolls) do
  begin
    if Rolls <> '' then
      Rolls := Rolls + ', ';
    Rolls := Rolls + RollText(It.Rolls[I]);
  end;
  if Rolls <> '' then
    Dest.Add('      ' + Rolls);
  if It.Talent <> '' then
    Dest.Add('      Talent : ' + Cat.TalentCaption(It.Talent));
end;

procedure TfrmMain.DescribeLoadout(Dest: TStrings; const L: TLoadout; const Sc: TScore);
var
  I: Integer;
begin
  Dest.Add('À ÉQUIPER');
  for I := 0 to 5 do
    if L.Filled[I] then
      AddItemLine(Dest, GEAR_SLOT_IDS[I], L.Slots[I]);
  if L.HasPrimary then
    AddItemLine(Dest, 'primary', L.Primary);
  if L.HasSecondary then
    AddItemLine(Dest, 'secondary', L.Secondary);
  if L.HasSidearm then
    AddItemLine(Dest, 'sidearm', L.Sidearm);
  if L.Skill1 <> '' then
  begin
    if L.Skill2 <> '' then
      Dest.Add('Compétences conseillées : ' + L.Skill1 + ', ' + L.Skill2)
    else
      Dest.Add('Compétence conseillée : ' + L.Skill1);
  end;
  Dest.Add('');
  Dest.Add('BONUS ET CALCUL');
  for I := 0 to High(Sc.Lines) do
    Dest.Add(Sc.Lines[I]);
end;

function TfrmMain.ResultCaption(Index: Integer): string;
begin
  with LastResults[Index] do
  begin
    Result := FormatFloat('0.0', Score.Total) + '  —  ' +
      Cat.Localized(Loadout.Slots[GS_CHEST].Name, Loadout.Slots[GS_CHEST].NameFr);
    if Loadout.HasPrimary then
      Result := Result + ' / ' + Cat.Localized(Loadout.Primary.Name, Loadout.Primary.NameFr);
  end;
end;

procedure TfrmMain.ShowResult(Index: Integer);
begin
  GenMemo.Lines.BeginUpdate;
  try
    GenMemo.Clear;
    DescribeLoadout(GenMemo.Lines, LastResults[Index].Loadout, LastResults[Index].Score);
    if LastResults[Index].SkillReason <> '' then
      GenMemo.Lines.Add('Choix des compétences : ' + LastResults[Index].SkillReason);
  finally
    GenMemo.Lines.EndUpdate;
  end;
  GenMemo.SelStart := 0;
  FView.ShowBuild(Cat, LastResults[Index].Loadout, LastResults[Index].Score, FLastReq,
    Format('Build n°%d — %s', [Index + 1, GenObjective.Items[ObjectiveIndex(FLastReq.Objective)]]),
    LastResults[Index].SkillReason);
  GenScroll.VertScrollBar.Position := 0;
end;

{ Enregistre la fiche affichée en PNG, pour la partager. }
procedure TfrmMain.ExportImageClick(Sender: TObject);
var
  Dialog: TSaveDialog;
begin
  if not FView.HasBuild then
  begin
    ShowMessage('Générez puis sélectionnez un build à exporter.');
    Exit;
  end;
  Dialog := TSaveDialog.Create(Self);
  try
    Dialog.Title := 'Exporter la fiche du build';
    Dialog.Filter := 'Image PNG|*.png';
    Dialog.DefaultExt := 'png';
    Dialog.FileName := Format('build-%d.png', [GenList.ItemIndex + 1]);
    Dialog.Options := Dialog.Options + [ofOverwritePrompt];
    if not Dialog.Execute then
      Exit;
    if FView.SaveToPng(Dialog.FileName, Max(1200, FView.Width)) then
      SetStatus('Fiche exportée : ' + Dialog.FileName);
  finally
    Dialog.Free;
  end;
end;

procedure TfrmMain.ShowNoBuild(const Lines: string);
begin
  FView.ShowEmpty(Lines);
  GenScroll.VertScrollBar.Position := 0;
end;

{ Liste des résultats : rang, score, cœurs et pièces maîtresses sur deux lignes. }
procedure TfrmMain.GenListDrawItem(Control: TWinControl; Index: Integer; ARect: TRect;
  State: TOwnerDrawState);
const
  CoreRgb: array[0..2] of array[0..2] of Byte = ((222, 64, 64), (56, 132, 232), (232, 182, 36));
var
  C: TCanvas;
  Line1, Line2, S: string;
  X, Y, I, Chip: Integer;
  Cores: array[0..2] of Integer;
  Muted: TColor;
begin
  C := GenList.Canvas;
  if odSelected in State then
  begin
    C.Brush.Color := clHighlight;
    C.Font.Color := clHighlightText;
    Muted := clHighlightText;
  end
  else
  begin
    C.Brush.Color := GenList.Color;
    C.Font.Color := GenList.Font.Color;
    if Dark then
      Muted := uTheme.ColMuted
    else
      Muted := clGrayText;
  end;
  C.FillRect(ARect);
  if (Index < 0) or (Index > High(LastResults)) then
  begin
    if (Index >= 0) and (Index < GenList.Count) then
      C.TextOut(ARect.Left + 6, ARect.Top + 4, GenList.Items[Index]);
    Exit;
  end;
  with LastResults[Index] do
  begin
    Line1 := Format('#%d   %s', [Index + 1, FormatFloat('0.0', Score.Total)]);
    Line2 := Cat.Localized(Loadout.Slots[GS_CHEST].Name, Loadout.Slots[GS_CHEST].NameFr);
    if Loadout.HasPrimary then
      Line2 := Line2 + ' · ' + Cat.Localized(Loadout.Primary.Name, Loadout.Primary.NameFr);
    Cores[0] := Score.RedCores;
    Cores[1] := Score.BlueCores;
    Cores[2] := Score.YellowCores;
  end;
  X := ARect.Left + 8;
  Y := ARect.Top + 6;
  C.Brush.Style := bsClear;
  C.Font.Style := [fsBold];
  C.TextOut(X, Y, Line1);
  C.Font.Style := [];
  { pastilles des cœurs, alignées à droite }
  Chip := C.TextHeight('0') + 2;
  X := ARect.Right - 8;
  for I := 2 downto 0 do
  begin
    S := IntToStr(Cores[I]);
    Dec(X, Chip + 4);
    C.Brush.Style := bsSolid;
    C.Brush.Color := RGBToColor(CoreRgb[I][0], CoreRgb[I][1], CoreRgb[I][2]);
    C.Pen.Color := C.Brush.Color;
    C.Rectangle(X, Y, X + Chip + 2, Y + Chip);
    C.Brush.Style := bsClear;
    C.Font.Color := clWhite;
    C.Font.Style := [fsBold];
    C.TextOut(X + (Chip + 2 - C.TextWidth(S)) div 2, Y + 1, S);
    Dec(X, 2);
  end;
  C.Font.Style := [];
  C.Font.Color := Muted;
  C.Brush.Style := bsClear;
  C.TextRect(Rect(ARect.Left + 8, Y + Chip + 4, ARect.Right - 6, ARect.Bottom - 2),
    ARect.Left + 8, Y + Chip + 4, Line2);
end;

procedure TfrmMain.DescribeBonuses(Dest: TStrings; const OwnerKind, OwnerId: string);
var
  Bag: TBonusBag;
  I: Integer;
  Value: string;
begin
  Bag := Cat.BonusesOf(OwnerKind, OwnerId);
  if Bag = nil then
    Exit;
  for I := 0 to High(Bag.Items) do
    if Bag.Items[I].StatId <> '' then
    begin
      Value := FormatFloat('#,##0.##', Bag.Items[I].Amount);
      if Bag.Items[I].IsPercent then
        Value := Value + ' %';
      Dest.Add(Format('%d pièce(s) : +%s %s',
        [Bag.Items[I].Pieces, Value, Cat.StatCaption(Bag.Items[I].StatId)]));
    end;
end;

procedure TfrmMain.OptimizeProgress(Pct: Integer; const Msg: string);
begin
  SetStatus(Format('Recherche %d %% — %s', [Pct, Msg]));
  Status.Update;
end;

function TfrmMain.SelectedObjective: string;
begin
  case GenObjective.ItemIndex of
    1: Result := 'tank';
    2: Result := 'skill';
    3: Result := 'hybrid';
    4: Result := 'custom';
  else
    Result := 'dps';
  end;
end;

procedure TfrmMain.ApplyLook;
begin
  ApplyTheme(Self, Dark);
  if FView <> nil then
  begin
    FView.Dark := Dark;
    GenScroll.Color := FView.Color;
  end;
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
  KeepSet := GenSpec.ItemIndex;
  GenSpec.Items.Clear;
  GenSpec.Items.Add('(aucune spécialisation)');
  for I := 0 to High(Cat.Specs) do
    GenSpec.Items.Add(Cat.Specs[I].Name);
  if (KeepSet < 0) or (KeepSet >= GenSpec.Items.Count) then
    KeepSet := 0;
  GenSpec.ItemIndex := KeepSet;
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
      GenList.Items.Add(ResultCaption(I));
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
        RefGrid.Cells[1, Row] := Cat.StatCaption(Cat.Brands[I].DefaultCore);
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
  begin
    RefGrid.RowCount := 2;
    RefGrid.Rows[1].Clear;
  end
  else
    RefGrid.RowCount := Row;
  RefMemo.Clear;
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
  else if RefKind.ItemIndex = 1 then
  begin
    I := Cat.FindGear(Id);
    if I >= 0 then
    begin
      RefMemo.Lines.Add(FrSlot(Cat.Gear[I].Slot));
      RefMemo.Lines.Add('');
      if Cat.Gear[I].SetId <> '' then
      begin
        RefMemo.Lines.Add('Ensemble ' + Cat.Localized(Cat.Gear[I].SetName, Cat.Gear[I].SetNameFr));
        DescribeBonuses(RefMemo.Lines, 'gearset', Cat.Gear[I].SetId);
      end
      else if Cat.Gear[I].BrandId <> '' then
      begin
        RefMemo.Lines.Add('Marque ' + Cat.Localized(Cat.Gear[I].BrandName, Cat.Gear[I].BrandNameFr));
        DescribeBonuses(RefMemo.Lines, 'brand', Cat.Gear[I].BrandId);
      end;
      if Cat.Gear[I].Talent <> '' then
        RefMemo.Lines.Add('Talent : ' + Cat.TalentCaption(Cat.Gear[I].Talent));
    end;
  end
  else if RefKind.ItemIndex = 3 then
    DescribeBonuses(RefMemo.Lines, 'brand', Id)
  else if RefKind.ItemIndex = 4 then
  begin
    DescribeBonuses(RefMemo.Lines, 'gearset', Id);
    if Cat.SetById(Id).Talent4 <> '' then
      RefMemo.Lines.Add('4 pièces : ' + Cat.TalentCaption(Cat.SetById(Id).Talent4));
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

function TfrmMain.BuildRequestFromScreen: TBuildRequest;
begin
  Result := FOptions;
  Result.Objective := SelectedObjective;
  { Les pondérations doivent suivre l'objectif : elles servent ensuite au
    recalcul et à l'enregistrement du build. « Personnalisé » garde les siennes. }
  ApplyObjectivePreset(Result);
  Result.UseWatch := GenWatch.Checked;
  Result.InGroup := GenGroup.Checked;
  Result.UseBestWeaponMods := GenMods.Checked;
  Result.RequireExoticGear := GenExGear.Checked;
  Result.RequireExoticWeapon := GenExWeap.Checked;
  Result.RequireSetId := '';
  if (Cat <> nil) and (GenSet.ItemIndex > 0) then
    Result.RequireSetId := Cat.Sets[PtrInt(GenSet.Items.Objects[GenSet.ItemIndex])].Id;
  Result.RequireBrandId := '';
  if (Cat <> nil) and (GenBrand.ItemIndex > 0) then
  begin
    Result.RequireBrandId := Cat.Brands[PtrInt(GenBrand.Items.Objects[GenBrand.ItemIndex])].Id;
    Result.RequireBrandPieces := Max(1, GenBrandPieces.ItemIndex + 1);
  end;
  Result.Specialization := '';
  if (Cat <> nil) and (GenSpec.ItemIndex > 0) then
    Result.Specialization := Cat.Specs[GenSpec.ItemIndex - 1].Id;
end;

{ Rappelle sous les boutons les réglages avancés actifs. }
procedure TfrmMain.ShowOptionsSummary;
var
  Parts: string;
  I, Locks, Talents: Integer;

  procedure Add(const Text: string);
  begin
    if Parts <> '' then
      Parts := Parts + ' · ';
    Parts := Parts + Text;
  end;

begin
  Parts := '';
  Locks := 0;
  Talents := 0;
  for I := 0 to 5 do
  begin
    if (FOptions.LockedRef[I] <> '') or (FOptions.LockedUid[I] <> 0) then
      Inc(Locks);
    if FOptions.RequiredTalent[I] <> '' then
      Inc(Talents);
  end;
  for I := 0 to 2 do
    if FOptions.LockedWeaponRef[I] <> '' then
      Inc(Locks);
  if FOptions.RequiredWeaponTalent <> '' then
    Inc(Talents);
  if Locks > 0 then
    Add(IntToStr(Locks) + ' pièce(s) imposée(s)');
  if Talents > 0 then
    Add(IntToStr(Talents) + ' talent(s) imposé(s)');
  for I := 0 to 1 do
    if FOptions.WeaponClass[I] <> '' then
      Add(FrClass(FOptions.WeaponClass[I]));
  if FOptions.RequireSet2Id <> '' then
    Add('second ensemble');
  if FOptions.RequireBrand2Id <> '' then
    Add('seconde marque');
  if FOptions.MinRed + FOptions.MinBlue + FOptions.MinYellow > 0 then
    Add(Format('cœurs ≥ %d/%d/%d', [FOptions.MinRed, FOptions.MinBlue, FOptions.MinYellow]));
  if (FOptions.MinCritChance > 0) or (FOptions.MinCritDamage > 0) or
     (FOptions.MinArmor > 0) or (FOptions.MinSkillTier > 0) then
    Add('statistiques minimales');
  if FOptions.ForbidExoticGear or FOptions.ForbidExoticWeapon or FOptions.ForbidNamed then
    Add('familles interdites');
  if Length(FOptions.ExcludedRefs) > 0 then
    Add(IntToStr(Length(FOptions.ExcludedRefs)) + ' exclusion(s)');
  if FOptions.HeadshotCapPct > 0 then
    Add('tête ≤ ' + IntToStr(FOptions.HeadshotCapPct) + ' %');
  if FOptions.NoSynergy then
    Add('synergie désactivée');
  if Parts = '' then
    Parts := 'aucun';
  lblOptions.Caption := 'Réglages avancés : ' + Parts + '. Jamais plus de 2 exotiques (1 armure, 1 arme).';
end;

procedure TfrmMain.OptionsClick(Sender: TObject);
var
  Dialog: TfrmGenOptions;
begin
  if Cat = nil then
    Exit;
  Dialog := TfrmGenOptions.Create(Self);
  try
    ApplyTheme(Dialog, Dark);
    if Dialog.Execute(Cat, FOptions, FResultCount) then
      ShowOptionsSummary;
  finally
    Dialog.Free;
  end;
end;

procedure TfrmMain.RefineClick(Sender: TObject);
var
  Dialog: TfrmRefine;
  Idx: Integer;
  Outcome: TRefineOutcome;
  L: TLoadout;
begin
  Idx := GenList.ItemIndex;
  if (Cat = nil) or (Idx < 0) or (Idx > High(LastResults)) then
  begin
    ShowMessage('Générez puis sélectionnez un build à affiner.');
    Exit;
  end;
  L := LastResults[Idx].Loadout;
  Dialog := TfrmRefine.Create(Self);
  try
    ApplyTheme(Dialog, Dark);
    Outcome := Dialog.Execute(Cat, FLastPool, FLastReq, L, FOptions);
  finally
    Dialog.Free;
  end;
  if Outcome = roCancel then
    Exit;
  ShowOptionsSummary;
  if Outcome = roRegenerate then
    GenerateClick(Sender)
  else
  begin
    LastResults[Idx].Loadout := L;
    LastResults[Idx].Score := ScoreLoadout(L, Cat, FLastReq);
    GenList.Items[Idx] := ResultCaption(Idx);
    GenList.ItemIndex := Idx;
    ShowResult(Idx);
  end;
end;

procedure TfrmMain.SaveProfileClick(Sender: TObject);
var
  Dialog: TSaveDialog;
begin
  Dialog := TSaveDialog.Create(Self);
  try
    Dialog.Filter := 'Profil de génération|*.profil';
    Dialog.DefaultExt := 'profil';
    Dialog.Options := Dialog.Options + [ofOverwritePrompt];
    if Dialog.Execute then
    begin
      SaveProfile(Dialog.FileName, BuildRequestFromScreen, FResultCount, GenSource.ItemIndex = 1);
      SetStatus('Profil enregistré.');
    end;
  finally
    Dialog.Free;
  end;
end;

procedure TfrmMain.LoadProfileClick(Sender: TObject);
const
  OBJECTIVES: array[0..4] of string = ('dps', 'tank', 'skill', 'hybrid', 'custom');
var
  Dialog: TOpenDialog;
  Req: TBuildRequest;
  Count, I: Integer;
  FromReference: Boolean;
begin
  if Cat = nil then
    Exit;
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Filter := 'Profil de génération|*.profil';
    Dialog.Options := Dialog.Options + [ofFileMustExist];
    if not Dialog.Execute then
      Exit;
    LoadProfile(Dialog.FileName, Req, Count, FromReference);
  finally
    Dialog.Free;
  end;
  FOptions := Req;
  FResultCount := Count;
  for I := 0 to High(OBJECTIVES) do
    if OBJECTIVES[I] = Req.Objective then
      GenObjective.ItemIndex := I;
  GenSource.ItemIndex := Ord(FromReference);
  GenWatch.Checked := Req.UseWatch;
  GenGroup.Checked := Req.InGroup;
  GenMods.Checked := Req.UseBestWeaponMods;
  GenExGear.Checked := Req.RequireExoticGear;
  GenExWeap.Checked := Req.RequireExoticWeapon;
  GenSet.ItemIndex := 0;
  for I := 1 to GenSet.Items.Count - 1 do
    if Cat.Sets[PtrInt(GenSet.Items.Objects[I])].Id = Req.RequireSetId then
      GenSet.ItemIndex := I;
  GenBrand.ItemIndex := 0;
  for I := 1 to GenBrand.Items.Count - 1 do
    if Cat.Brands[PtrInt(GenBrand.Items.Objects[I])].Id = Req.RequireBrandId then
      GenBrand.ItemIndex := I;
  GenBrandPieces.ItemIndex := EnsureRange(Req.RequireBrandPieces - 1, 0, GenBrandPieces.Items.Count - 1);
  GenSpec.ItemIndex := 0;
  for I := 0 to High(Cat.Specs) do
    if (Cat.Specs[I].Id = Req.Specialization) and (I + 1 < GenSpec.Items.Count) then
      GenSpec.ItemIndex := I + 1;
  ShowOptionsSummary;
  SetStatus('Profil chargé.');
end;

procedure TfrmMain.GenerateClick(Sender: TObject);
var
  Req: TBuildRequest;
  I: Integer;
  Messages: TStringList;
begin
  if Cat = nil then
    Exit;
  Screen.Cursor := crHourGlass;
  btnGenerate.Enabled := False;
  try
    Req := BuildRequestFromScreen;
    FLastFromReference := GenSource.ItemIndex = 1;
    if FLastFromReference then
      FLastPool := BuildTargetPool(Cat, Req)
    else
      FLastPool := Inventory;
    FLastReq := Req;
    LastResults := Optimize(Cat, FLastPool, Req, FResultCount, @OptimizeProgress);
    GenList.Clear;
    GenMemo.Clear;
    if Length(LastResults) > 0 then
      GenTabs.ActivePage := tsGenView;
    for I := 0 to High(LastResults) do
      GenList.Items.Add(ResultCaption(I));
    if Length(LastResults) > 0 then
    begin
      GenList.ItemIndex := 0;
      ShowResult(0);
      SetStatus(IntToStr(Length(LastResults)) + ' build(s) trouvé(s).');
    end
    else
    begin
      GenMemo.Lines.Add('Aucun build ne respecte les contraintes.');
      Messages := TStringList.Create;
      try
        DiagnoseRequest(Cat, FLastPool, Req, Messages);
        GenMemo.Lines.AddStrings(Messages);
      finally
        Messages.Free;
      end;
      if not FLastFromReference then
        GenMemo.Lines.Add('La source est votre inventaire : ajoutez des pièces, ou choisissez « Base complète (cible) ».');
      ShowNoBuild(GenMemo.Lines.Text);
      SetStatus('Aucun build.');
    end;
  finally
    btnGenerate.Enabled := True;
    Screen.Cursor := crDefault;
  end;
end;

procedure TfrmMain.GenListClick(Sender: TObject);
var
  Idx: Integer;
begin
  Idx := GenList.ItemIndex;
  if (Idx < 0) or (Idx > High(LastResults)) then
    Exit;
  ShowResult(Idx);
end;

procedure TfrmMain.SaveResultClick(Sender: TObject);
var
  BuildName: string;
begin
  if (Length(LastResults) = 0) or (GenList.ItemIndex < 0) then
    Exit;
  BuildName := InputBox('Enregistrer le build', 'Nom', 'Build ' + GenObjective.Text);
  if Trim(BuildName) = '' then
    Exit;
  { On enregistre la demande qui a produit le résultat, pas l'état actuel des cases. }
  SaveBuild(Session, BuildName, LastResults[GenList.ItemIndex].Loadout,
    LastResults[GenList.ItemIndex].Score, FLastReq, FLastFromReference);
  RefreshSaved;
  ShowMessage('Build enregistré.');
end;

function TfrmMain.SelectedBuildId: Integer;
begin
  Result := 0;
  if (SavedGrid.Row >= 1) and (SavedGrid.Row < SavedGrid.RowCount) then
    Result := StrToIntDef(SavedGrid.Cells[3, SavedGrid.Row], 0);
end;

procedure TfrmMain.BuildViewClick(Sender: TObject);
var
  Id: Integer;
  L: TLoadout;
  Sc: TScore;
  Req: TBuildRequest;
  BuildName, Summary, Notes: string;
  Lines: TStringList;
begin
  Id := SelectedBuildId;
  if (Id = 0) or (Cat = nil) then
    Exit;
  LoadBuild(Session, Cat, Id, L, Sc, Req, BuildName, Summary);
  FillTargetRolls(L, Cat, Req);
  Sc := ScoreLoadout(L, Cat, Req);
  Notes := BuildNotes(Session, Id);
  Lines := TStringList.Create;
  try
    if Notes <> '' then
    begin
      Lines.Add(Notes);
      Lines.Add('Attributs non précisés par la source : meilleurs jets pour l''objectif.');
      Lines.Add('');
    end;
    DescribeLoadout(Lines, L, Sc);
    ShowText(BuildName, Lines.Text);
  finally
    Lines.Free;
  end;
end;

procedure TfrmMain.BuildDeleteClick(Sender: TObject);
var
  Id: Integer;
begin
  Id := SelectedBuildId;
  if Id = 0 then
    Exit;
  if MessageDlg('Supprimer le build « ' + SavedGrid.Cells[0, SavedGrid.Row] + ' » ?',
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  DeleteBuild(Session, Id);
  RefreshSaved;
  CmpMemo.Clear;
end;

function TfrmMain.ItemCaption(Uid: Integer): string;
var
  I: Integer;
begin
  Result := 'n° ' + IntToStr(Uid);
  for I := 0 to High(Inventory) do
    if Inventory[I].Uid = Uid then
      Exit(Cat.Localized(Inventory[I].Name, Inventory[I].NameFr) + ' (' + Result + ')');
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
    Msg := Msg + Format('%s est inférieur à %s. %s%s',
      [ItemCaption(Found[I].WorseUid), ItemCaption(Found[I].BetterUid), Found[I].Reason, LineEnding]);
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
  { L'objectif est celui choisi dans l'onglet Générateur. }
  Req := DefaultRequest;
  Req.Objective := SelectedObjective;
  Recal := SuggestRecal(Inventory[Idx], Cat, Req);
  ShowText('Recalibrage (' + GenObjective.Text + ')', Recal.Note);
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

{ Le chemin du fichier ini a la priorité ; sinon on cherche l'installation
  Firebird habituelle, puis le PATH. }
function FindGbak(const Configured: string): string;
const
  Versions: array[0..2] of string = ('Firebird_5_0', 'Firebird_4_0', 'Firebird_3_0');
var
  I: Integer;
  Candidate: string;
begin
  if Configured <> '' then
    Exit(Configured);
  for I := 0 to High(Versions) do
  begin
    Candidate := GetEnvironmentVariable('ProgramFiles') + PathDelim + 'Firebird' +
      PathDelim + Versions[I] + PathDelim + 'gbak.exe';
    if FileExists(Candidate) then
      Exit(Candidate);
  end;
  Result := 'gbak';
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
    Gbak := FindGbak(Cfg.GbakPath);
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
      try
        Proc.Execute;
      except
        on E: Exception do
        begin
          ShowMessage('gbak introuvable (' + Gbak + '). Renseignez paths/gbak dans division2.ini.');
          Exit;
        end;
      end;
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
  FillTargetRolls(LA, Cat, RA);
  FillTargetRolls(LB, Cat, RB);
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
    'Gestionnaire d''équipement The Division 2, version 1.2.' + LineEnding +
    'Données : div2hub/game-data (CC BY 4.0), snapshot du 27 novembre 2026.' + LineEnding +
    'Non affilié à Ubisoft.');
end;

end.
