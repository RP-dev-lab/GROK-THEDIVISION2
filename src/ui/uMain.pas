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
    procedure AboutClick(Sender: TObject);
  private
    Cfg: TAppConfig;
    Session: TDbSession;
    Cat: TCatalog;
    Inventory: TItemArray;
    Dark: Boolean;
    LastResults: TOptResultArray;
    procedure ConnectOrWizard;
    procedure ReloadAll;
    procedure SetStatus(const Msg: string);
    procedure SetupGrids;
    procedure RefreshHome;
    procedure RefreshInventory;
    procedure RefreshReference;
    procedure RefreshSaved;
    procedure ApplyLook;
    function SelectedInventory: Integer;
  end;

var
  frmMain: TfrmMain;

implementation

uses
  uTheme, uWizard, uItemEdit, uTextDlg, uMigrate, uRepo, uAnalysis,
  uExchange, Process;

{$R *.lfm}

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  Dark := True;
  SetupGrids;
  Cfg := TAppConfig.Create;
  Cfg.LoadFromFile(DefaultConfigPath);
  if Cfg.DataRoot = '' then
    Cfg.DataRoot := DetectDataRoot(ExtractFilePath(ParamStr(0)));
  if SameText(Cfg.Theme, 'light') then
    Dark := False;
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
  ShowText('À propos',
    'Gestionnaire d''équipement The Division 2.' + LineEnding +
    'Données : div2hub/game-data (CC BY 4.0), snapshot du 27 novembre 2026.' + LineEnding +
    'Non affilié à Ubisoft.');
end;

end.
