unit uItemEdit;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls,
  uModels, uCatalog;

type
  TfrmItemEdit = class(TForm)
    pnlTop: TPanel;
    lblSearch: TLabel;
    edSearch: TEdit;
    pnlBottom: TPanel;
    lblQty: TLabel;
    edQty: TEdit;
    cbFav: TCheckBox;
    lblNotes: TLabel;
    edNotes: TEdit;
    btnOk: TButton;
    btnCancel: TButton;
    pnlRolls: TPanel;
    lblTalent: TLabel;
    cbTalent: TComboBox;
    lblRoll1: TLabel;
    cbRoll1: TComboBox;
    edRoll1: TEdit;
    lblRoll2: TLabel;
    cbRoll2: TComboBox;
    edRoll2: TEdit;
    lblRoll3: TLabel;
    cbRoll3: TComboBox;
    edRoll3: TEdit;
    lblRoll4: TLabel;
    cbRoll4: TComboBox;
    edRoll4: TEdit;
    lblRoll5: TLabel;
    cbRoll5: TComboBox;
    edRoll5: TEdit;
    lblRoll6: TLabel;
    cbRoll6: TComboBox;
    edRoll6: TEdit;
    lblRoll7: TLabel;
    cbRoll7: TComboBox;
    edRoll7: TEdit;
    lblRoll8: TLabel;
    cbRoll8: TComboBox;
    edRoll8: TEdit;
    lblRoll9: TLabel;
    cbRoll9: TComboBox;
    edRoll9: TEdit;
    lbItems: TListBox;
    procedure FormShow(Sender: TObject);
    procedure edSearchChange(Sender: TObject);
    procedure lbItemsClick(Sender: TObject);
  private
    FCat: TCatalog;
    FCreating: Boolean;
    FSource: TItem;
    FCandidates: array of TItem;
    FRollKind: array[1..9] of string;
    FRollIndex: array[1..9] of Integer;
    FRollUsed: array[1..9] of Boolean;
    FTalentEn: TStringList;
    FRollIds: array[1..9] of TStringList;
    procedure PrepareKeys;
    function RollId(SlotN: Integer): string;
    function RollLabel(Index: Integer): TLabel;
    function RollCombo(Index: Integer): TComboBox;
    function RollEdit(Index: Integer): TEdit;
    procedure RefillList;
    procedure BuildRolls(const Template: TItem);
    procedure ApplyExisting;
    procedure RollChanged(Sender: TObject);
    procedure ValidateClose(Sender: TObject; var CanClose: Boolean);
    function RollRange(SlotN: Integer; out MinV, MaxV: Double): Boolean;
    procedure UpdateRollHint(SlotN: Integer);
  public
    destructor Destroy; override;
    function Execute(ACat: TCatalog; var Item: TItem; Creating: Boolean): Boolean;
  end;

function EditOwnedItem(ACat: TCatalog; var Item: TItem; const Creating: Boolean): Boolean;

var
  frmItemEdit: TfrmItemEdit;

implementation

{$R *.lfm}

destructor TfrmItemEdit.Destroy;
var
  SlotN: Integer;
begin
  FTalentEn.Free;
  for SlotN := 1 to 9 do
    FRollIds[SlotN].Free;
  inherited Destroy;
end;

procedure TfrmItemEdit.PrepareKeys;
var
  SlotN: Integer;
begin
  if FTalentEn = nil then
    FTalentEn := TStringList.Create;
  for SlotN := 1 to 9 do
    if FRollIds[SlotN] = nil then
      FRollIds[SlotN] := TStringList.Create;
end;

function TfrmItemEdit.RollId(SlotN: Integer): string;
var
  Combo: TComboBox;
begin
  Combo := RollCombo(SlotN);
  if (FRollIds[SlotN] <> nil) and (Combo.ItemIndex >= 0) and
     (Combo.ItemIndex < FRollIds[SlotN].Count) then
    Result := FRollIds[SlotN][Combo.ItemIndex]
  else
    Result := Combo.Text;
end;

function EditOwnedItem(ACat: TCatalog; var Item: TItem; const Creating: Boolean): Boolean;
var
  Dlg: TfrmItemEdit;
begin
  Dlg := TfrmItemEdit.Create(nil);
  try
    Result := Dlg.Execute(ACat, Item, Creating);
  finally
    Dlg.Free;
  end;
end;

function TfrmItemEdit.RollRange(SlotN: Integer; out MinV, MaxV: Double): Boolean;
var
  Attr: TAttributeInfo;
  GM: TGearModInfo;
  Id: string;
begin
  MinV := 0;
  MaxV := 0;
  Id := RollId(SlotN);
  Attr := FCat.AttributeById(Id);
  if Attr.Id <> '' then
  begin
    MinV := Attr.RangeMin;
    MaxV := Attr.RangeMax;
  end
  else
  begin
    GM := FCat.GearModById(Id);
    if GM.Id <> '' then
    begin
      MinV := GM.RangeMin;
      MaxV := GM.RangeMax;
    end;
  end;
  Result := MaxV > 0;
end;

procedure TfrmItemEdit.UpdateRollHint(SlotN: Integer);
var
  MinV, MaxV: Double;
begin
  if RollRange(SlotN, MinV, MaxV) then
    RollEdit(SlotN).Hint := 'De ' + FormatFloat('0.##', MinV) + ' à ' + FormatFloat('0.##', MaxV)
  else
    RollEdit(SlotN).Hint := '';
  RollEdit(SlotN).TextHint := RollEdit(SlotN).Hint;
  RollEdit(SlotN).ShowHint := True;
end;

{ Changer d'attribut propose le maximum du nouvel attribut. }
procedure TfrmItemEdit.RollChanged(Sender: TObject);
var
  SlotN: Integer;
  MinV, MaxV: Double;
begin
  for SlotN := 1 to 9 do
    if Sender = RollCombo(SlotN) then
    begin
      if RollRange(SlotN, MinV, MaxV) then
        RollEdit(SlotN).Text := FloatToStr(MaxV);
      UpdateRollHint(SlotN);
    end;
end;

procedure TfrmItemEdit.ValidateClose(Sender: TObject; var CanClose: Boolean);
var
  SlotN: Integer;
  V, MinV, MaxV: Double;
  Pct: Boolean;
begin
  CanClose := True;
  if ModalResult <> mrOk then
    Exit;
  if FCreating and (lbItems.ItemIndex < 0) then
  begin
    ShowMessage('Choisissez une pièce de la base de référence.');
    CanClose := False;
    Exit;
  end;
  if StrToIntDef(Trim(edQty.Text), 0) < 1 then
  begin
    ShowMessage('La quantité doit être un nombre entier, au moins 1.');
    CanClose := False;
    Exit;
  end;
  for SlotN := 1 to 9 do
  begin
    if not FRollUsed[SlotN] or (RollCombo(SlotN).Text = '') then
      Continue;
    if not TryParseNumber(RollEdit(SlotN).Text, V, Pct) or (V < 0) then
    begin
      ShowMessage('Valeur non numérique : ' + RollLabel(SlotN).Caption + ' (' + RollCombo(SlotN).Text + ').');
      CanClose := False;
      Exit;
    end;
    { Un jet au-dessus du maximum connu est possible après une mise à jour du jeu :
      on demande confirmation au lieu de refuser. }
    if RollRange(SlotN, MinV, MaxV) and (V > MaxV + 0.001) then
      if MessageDlg(RollCombo(SlotN).Text + ' : ' + FormatFloat('0.##', V) +
        ' dépasse le maximum connu (' + FormatFloat('0.##', MaxV) + '). Garder cette valeur ?',
        mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
      begin
        CanClose := False;
        Exit;
      end;
  end;
end;

function SlotKindCaption(const Kind: string): string;
begin
  if Kind = 'core' then Exit('Cœur');
  if Kind = 'minor' then Exit('Attribut');
  if Kind = 'mod' then Exit('Mod');
  Result := Kind;
end;

function TfrmItemEdit.RollLabel(Index: Integer): TLabel;
begin
  case Index of
    1: Result := lblRoll1;
    2: Result := lblRoll2;
    3: Result := lblRoll3;
    4: Result := lblRoll4;
    5: Result := lblRoll5;
    6: Result := lblRoll6;
    7: Result := lblRoll7;
    8: Result := lblRoll8;
  else
    Result := lblRoll9;
  end;
end;

function TfrmItemEdit.RollCombo(Index: Integer): TComboBox;
begin
  case Index of
    1: Result := cbRoll1;
    2: Result := cbRoll2;
    3: Result := cbRoll3;
    4: Result := cbRoll4;
    5: Result := cbRoll5;
    6: Result := cbRoll6;
    7: Result := cbRoll7;
    8: Result := cbRoll8;
  else
    Result := cbRoll9;
  end;
end;

function TfrmItemEdit.RollEdit(Index: Integer): TEdit;
begin
  case Index of
    1: Result := edRoll1;
    2: Result := edRoll2;
    3: Result := edRoll3;
    4: Result := edRoll4;
    5: Result := edRoll5;
    6: Result := edRoll6;
    7: Result := edRoll7;
    8: Result := edRoll8;
  else
    Result := edRoll9;
  end;
end;

procedure TfrmItemEdit.RefillList;
var
  I, N: Integer;
  Needle: string;
  It: TItem;
begin
  lbItems.Items.BeginUpdate;
  try
    lbItems.Clear;
    SetLength(FCandidates, 0);
    N := 0;
    Needle := LowerCase(Trim(edSearch.Text));
    for I := 0 to High(FCat.Gear) do
    begin
      It := FCat.Gear[I];
      if not NameMatches(Needle, It.Name, It.NameFr) and
         not NameMatches(Needle, It.BrandName, It.BrandNameFr) and
         not NameMatches(Needle, It.SetName, It.SetNameFr) then
        Continue;
      SetLength(FCandidates, N + 1);
      FCandidates[N] := It;
      lbItems.Items.Add(FCat.Localized(It.Name, It.NameFr) + ' — ' + FrSlot(It.Slot));
      Inc(N);
    end;
    for I := 0 to High(FCat.Weapons) do
    begin
      It := FCat.Weapons[I];
      if not NameMatches(Needle, It.Name, It.NameFr) then
        Continue;
      SetLength(FCandidates, N + 1);
      FCandidates[N] := It;
      lbItems.Items.Add(FCat.Localized(It.Name, It.NameFr) + ' — ' + FrClass(It.WeaponClass));
      Inc(N);
    end;
  finally
    lbItems.Items.EndUpdate;
  end;
end;

procedure TfrmItemEdit.BuildRolls(const Template: TItem);
var
  S, I, SlotN: Integer;
  Mode, Ident, Excl: string;
  HasValue, Pct: Boolean;
  Value: Double;
  Attrs: TAttributeArray;
  Combo: TComboBox;
  Edit: TEdit;
begin
  PrepareKeys;
  FTalentEn.Clear;
  cbTalent.Items.Clear;
  cbTalent.Text := '';
  cbTalent.Enabled := True;
  for SlotN := 1 to 9 do
  begin
    FRollUsed[SlotN] := False;
    FRollKind[SlotN] := '';
    FRollIndex[SlotN] := 0;
    FRollIds[SlotN].Clear;
    RollLabel(SlotN).Visible := False;
    RollCombo(SlotN).Visible := False;
    RollEdit(SlotN).Visible := False;
    RollCombo(SlotN).Items.Clear;
    RollCombo(SlotN).Enabled := True;
    RollEdit(SlotN).Text := '';
  end;
  SlotN := 0;
  for S := 0 to High(Template.Specs) do
  begin
    ParseSlotSpec(Template.Specs[S].Spec, Mode, Ident, HasValue, Value, Pct, Excl);
    if Template.Specs[S].Kind = 'talent' then
    begin
      if Mode = 'fixed' then
      begin
        FTalentEn.Add(Ident);
        cbTalent.Items.Add(FCat.TalentCaption(Ident));
        cbTalent.ItemIndex := 0;
        cbTalent.Enabled := False;
      end
      else
        for I := 0 to High(FCat.Talents) do
          if HasToken(FCat.Talents[I].Compatibility, Ident) then
          begin
            FTalentEn.Add(FCat.Talents[I].Name);
            cbTalent.Items.Add(FCat.Localized(FCat.Talents[I].Name, FCat.Talents[I].NameFr));
          end;
    end
    else if ((Template.Specs[S].Kind = 'core') or (Template.Specs[S].Kind = 'minor') or
            (Template.Specs[S].Kind = 'mod')) and (SlotN < 9) then
    begin
      Inc(SlotN);
      FRollUsed[SlotN] := True;
      FRollKind[SlotN] := Template.Specs[S].Kind;
      FRollIndex[SlotN] := Template.Specs[S].Index;
      RollLabel(SlotN).Visible := True;
      RollLabel(SlotN).Caption := SlotKindCaption(Template.Specs[S].Kind) + ' ' + IntToStr(Template.Specs[S].Index);
      Combo := RollCombo(SlotN);
      Edit := RollEdit(SlotN);
      Combo.Visible := True;
      Edit.Visible := True;
      Combo.Items.Clear;
      if Mode = 'fixed' then
      begin
        FRollIds[SlotN].Add(Ident);
        if FCat.AttributeById(Ident).Id <> '' then
          Combo.Items.Add(FCat.StatCaption(FCat.AttributeById(Ident).StatId))
        else
          Combo.Items.Add(Ident);
        Combo.ItemIndex := 0;
        Combo.Enabled := False;
        if HasValue then
          Edit.Text := FloatToStr(Value)
        else if FCat.AttributeById(Ident).Id <> '' then
          Edit.Text := FloatToStr(FCat.AttributeById(Ident).RangeMax)
        else
          Edit.Text := '0';
      end
      else if (Mode = 'type') and (Template.Specs[S].Kind = 'mod') then
      begin
        for I := 0 to High(FCat.GearMods) do
        begin
          FRollIds[SlotN].Add(FCat.GearMods[I].Id);
          Combo.Items.Add(FCat.StatCaption(FCat.GearMods[I].StatId));
        end;
        if Combo.Items.Count > 0 then
        begin
          Combo.ItemIndex := 0;
          Edit.Text := FloatToStr(FCat.GearMods[0].RangeMax);
        end;
      end
      else if Mode = 'type' then
      begin
        Attrs := FCat.AttributesMatching(Ident, Excl);
        for I := 0 to High(Attrs) do
        begin
          FRollIds[SlotN].Add(Attrs[I].Id);
          Combo.Items.Add(FCat.StatCaption(Attrs[I].StatId));
        end;
        if Combo.Items.Count > 0 then
        begin
          { Deux emplacements d'attribut ne portent pas le même : on propose le suivant. }
          Combo.ItemIndex := 0;
          if (Template.Specs[S].Kind = 'minor') and (Template.Specs[S].Index > 1) then
            Combo.ItemIndex := Min(Template.Specs[S].Index - 1, Combo.Items.Count - 1);
          Edit.Text := FloatToStr(FCat.AttributeById(FRollIds[SlotN][Combo.ItemIndex]).RangeMax);
        end;
      end;
      UpdateRollHint(SlotN);
    end;
  end;
  if Template.Talent <> '' then
  begin
    cbTalent.ItemIndex := FTalentEn.IndexOf(Template.Talent);
    if cbTalent.ItemIndex < 0 then
      cbTalent.Text := Template.Talent;
  end;
end;

procedure TfrmItemEdit.ApplyExisting;
var
  SlotN, J: Integer;
  Combo: TComboBox;
begin
  for SlotN := 1 to 9 do
    if FRollUsed[SlotN] then
      for J := 0 to High(FSource.Rolls) do
        if (FSource.Rolls[J].SlotKind = FRollKind[SlotN]) and
           (FSource.Rolls[J].SlotIndex = FRollIndex[SlotN]) then
        begin
          Combo := RollCombo(SlotN);
          Combo.ItemIndex := FRollIds[SlotN].IndexOf(FSource.Rolls[J].AttributeId);
          if Combo.ItemIndex < 0 then
            Combo.Text := FSource.Rolls[J].AttributeId;
          RollEdit(SlotN).Text := FloatToStr(FSource.Rolls[J].Value);
          UpdateRollHint(SlotN);
        end;
end;

procedure TfrmItemEdit.FormShow(Sender: TObject);
var
  SlotN: Integer;
begin
  OnCloseQuery := @ValidateClose;
  for SlotN := 1 to 9 do
    RollCombo(SlotN).OnChange := @RollChanged;
  edSearch.Text := FSource.Name;
  edQty.Text := IntToStr(FSource.Quantity);
  cbFav.Checked := FSource.Favourite;
  edNotes.Text := FSource.Notes;
  RefillList;
  if FCreating then
  begin
    lbItems.Enabled := True;
    edSearch.Enabled := True;
  end
  else
  begin
    lbItems.Enabled := False;
    edSearch.Enabled := False;
    BuildRolls(FSource);
    ApplyExisting;
  end;
end;

procedure TfrmItemEdit.edSearchChange(Sender: TObject);
begin
  if (FCat <> nil) and edSearch.Enabled then
    RefillList;
end;

procedure TfrmItemEdit.lbItemsClick(Sender: TObject);
begin
  if FCreating and (lbItems.ItemIndex >= 0) then
    BuildRolls(FCandidates[lbItems.ItemIndex]);
end;

function TfrmItemEdit.Execute(ACat: TCatalog; var Item: TItem; Creating: Boolean): Boolean;
var
  SlotN: Integer;
  Chosen: TItem;
  Roll: TRoll;
  SavedUid: Integer;
  Pct: Boolean;
begin
  Result := False;
  PrepareKeys;
  FCat := ACat;
  FCreating := Creating;
  FSource := Item;
  SavedUid := Item.Uid;
  if ShowModal <> mrOk then
    Exit;
  if Creating then
  begin
    if lbItems.ItemIndex < 0 then
      Exit;
    Chosen := FCandidates[lbItems.ItemIndex];
    Chosen.Uid := 0;
  end
  else
  begin
    Chosen := FSource;
    Chosen.Uid := SavedUid;
  end;
  Item := Chosen;
  Item.Quantity := StrToIntDef(edQty.Text, 1);
  if Item.Quantity < 1 then
    Item.Quantity := 1;
  Item.Favourite := cbFav.Checked;
  Item.Notes := edNotes.Text;
  if (cbTalent.ItemIndex >= 0) and (cbTalent.ItemIndex < FTalentEn.Count) then
    Item.Talent := FTalentEn[cbTalent.ItemIndex]
  else
    Item.Talent := cbTalent.Text;
  SetLength(Item.Rolls, 0);
  for SlotN := 1 to 9 do
  begin
    if not FRollUsed[SlotN] then
      Continue;
    if RollCombo(SlotN).Text = '' then
      Continue;
    Roll := Default(TRoll);
    Roll.SlotKind := FRollKind[SlotN];
    Roll.SlotIndex := FRollIndex[SlotN];
    Roll.AttributeId := RollId(SlotN);
    if not TryParseNumber(RollEdit(SlotN).Text, Roll.Value, Pct) then
      Roll.Value := 0;
    Roll.IsPercent := True;
    FCat.ResolveRoll(Roll);
    SetLength(Item.Rolls, Length(Item.Rolls) + 1);
    Item.Rolls[High(Item.Rolls)] := Roll;
  end;
  Result := True;
end;

end.
