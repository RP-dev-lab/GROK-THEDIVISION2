unit uItemEdit;

{$mode objfpc}{$H+}

interface

uses
  uModels, uCatalog;

function EditOwnedItem(Cat: TCatalog; var Item: TItem; const Creating: Boolean): Boolean;

implementation

uses
  SysUtils, Classes, Forms, Controls, StdCtrls, ExtCtrls, Dialogs, uScoring;

type
  TRollEdit = record
    Kind: string;
    Index: Integer;
    Spec: string;
    Attr: TComboBox;
    Value: TEdit;
  end;

  TItemDlg = class
    Cat: TCatalog;
    Creating: Boolean;
    Source: TItem;
    F: TForm;
    Search: TEdit;
    List: TListBox;
    RollsHost: TScrollBox;
    Talent: TComboBox;
    Qty: TEdit;
    Notes: TEdit;
    Fav: TCheckBox;
    Candidates: array of TItem;
    Editors: array of TRollEdit;
    procedure SearchChange(Sender: TObject);
    procedure ListClick(Sender: TObject);
    procedure RefillList;
    procedure BuildRolls(const Template: TItem);
    procedure ApplyExisting;
    function Execute(var Item: TItem): Boolean;
  end;

procedure TItemDlg.RefillList;
var
  I, N: Integer;
  Needle: string;
  It: TItem;
begin
  List.Items.BeginUpdate;
  try
    List.Clear;
    SetLength(Candidates, 0);
    N := 0;
    Needle := LowerCase(Trim(Search.Text));
    for I := 0 to High(Cat.Gear) do
    begin
      It := Cat.Gear[I];
      if (Needle <> '') and (Pos(Needle, LowerCase(It.Name)) = 0) and
         (Pos(Needle, LowerCase(It.BrandName)) = 0) and
         (Pos(Needle, LowerCase(It.SetName)) = 0) then
        Continue;
      if N >= 80 then
        Break;
      SetLength(Candidates, N + 1);
      Candidates[N] := It;
      List.Items.Add(It.Name + ' — ' + FrSlot(It.Slot));
      Inc(N);
    end;
    for I := 0 to High(Cat.Weapons) do
    begin
      if N >= 120 then
        Break;
      It := Cat.Weapons[I];
      if (Needle <> '') and (Pos(Needle, LowerCase(It.Name)) = 0) then
        Continue;
      SetLength(Candidates, N + 1);
      Candidates[N] := It;
      List.Items.Add(It.Name + ' — ' + FrClass(It.WeaponClass));
      Inc(N);
    end;
  finally
    List.Items.EndUpdate;
  end;
end;

procedure TItemDlg.BuildRolls(const Template: TItem);
var
  S, I, Top: Integer;
  Mode, Ident, Excl: string;
  HasValue, Pct: Boolean;
  Value: Double;
  Attrs: TAttributeArray;
  Lab: TLabel;
  Ed: TRollEdit;
begin
  while RollsHost.ControlCount > 0 do
    RollsHost.Controls[0].Free;
  SetLength(Editors, 0);
  Top := 4;
  Talent.Items.Clear;
  Talent.Text := Template.Talent;
  Talent.Enabled := True;
  for S := 0 to High(Template.Specs) do
  begin
    ParseSlotSpec(Template.Specs[S].Spec, Mode, Ident, HasValue, Value, Pct, Excl);
    if Template.Specs[S].Kind = 'talent' then
    begin
      if Mode = 'fixed' then
      begin
        Talent.Items.Add(Ident);
        Talent.ItemIndex := 0;
        Talent.Enabled := False;
      end
      else
        for I := 0 to High(Cat.Talents) do
          if HasToken(Cat.Talents[I].Compatibility, Ident) then
            Talent.Items.Add(Cat.Talents[I].Name);
    end
    else if (Template.Specs[S].Kind = 'core') or (Template.Specs[S].Kind = 'minor') or
            (Template.Specs[S].Kind = 'mod') then
    begin
      Lab := TLabel.Create(F);
      Lab.Parent := RollsHost;
      Lab.Left := 4;
      Lab.Top := Top + 4;
      Lab.Caption := Template.Specs[S].Kind + ' ' + IntToStr(Template.Specs[S].Index);
      Ed.Kind := Template.Specs[S].Kind;
      Ed.Index := Template.Specs[S].Index;
      Ed.Spec := Template.Specs[S].Spec;
      Ed.Attr := TComboBox.Create(F);
      Ed.Attr.Parent := RollsHost;
      Ed.Attr.Left := 90;
      Ed.Attr.Top := Top;
      Ed.Attr.Width := 220;
      Ed.Value := TEdit.Create(F);
      Ed.Value.Parent := RollsHost;
      Ed.Value.Left := 316;
      Ed.Value.Top := Top;
      Ed.Value.Width := 70;
      if Mode = 'fixed' then
      begin
        Ed.Attr.Items.Add(Ident);
        Ed.Attr.ItemIndex := 0;
        Ed.Attr.Enabled := False;
        if HasValue then
          Ed.Value.Text := FloatToStr(Value)
        else if Cat.AttributeById(Ident).Id <> '' then
          Ed.Value.Text := FloatToStr(Cat.AttributeById(Ident).RangeMax)
        else
          Ed.Value.Text := '0';
      end
      else if (Mode = 'type') and (Template.Specs[S].Kind = 'mod') then
      begin
        for I := 0 to High(Cat.GearMods) do
          Ed.Attr.Items.Add(Cat.StatFr(Cat.GearMods[I].StatId));
        Ed.Attr.Items.Clear;
        for I := 0 to High(Cat.GearMods) do
          Ed.Attr.Items.Add(Cat.GearMods[I].Id);
        if Ed.Attr.Items.Count > 0 then
          Ed.Attr.ItemIndex := 0;
      end
      else if Mode = 'type' then
      begin
        Attrs := Cat.AttributesMatching(Ident, Excl);
        for I := 0 to High(Attrs) do
          Ed.Attr.Items.Add(Attrs[I].Id);
        if Ed.Attr.Items.Count > 0 then
        begin
          Ed.Attr.ItemIndex := 0;
          Ed.Value.Text := FloatToStr(Cat.AttributeById(Ed.Attr.Text).RangeMax);
        end;
      end;
      SetLength(Editors, Length(Editors) + 1);
      Editors[High(Editors)] := Ed;
      Top := Top + 30;
    end;
  end;
  if Template.Talent <> '' then
  begin
    Talent.ItemIndex := Talent.Items.IndexOf(Template.Talent);
    if Talent.ItemIndex < 0 then
      Talent.Text := Template.Talent;
  end;
end;

procedure TItemDlg.ApplyExisting;
var
  I, J: Integer;
begin
  for I := 0 to High(Editors) do
    for J := 0 to High(Source.Rolls) do
      if (Source.Rolls[J].SlotKind = Editors[I].Kind) and
         (Source.Rolls[J].SlotIndex = Editors[I].Index) then
      begin
        Editors[I].Attr.ItemIndex := Editors[I].Attr.Items.IndexOf(Source.Rolls[J].AttributeId);
        if Editors[I].Attr.ItemIndex < 0 then
          Editors[I].Attr.Text := Source.Rolls[J].AttributeId;
        Editors[I].Value.Text := FloatToStr(Source.Rolls[J].Value);
      end;
end;

procedure TItemDlg.SearchChange(Sender: TObject);
begin
  RefillList;
end;

procedure TItemDlg.ListClick(Sender: TObject);
begin
  if List.ItemIndex >= 0 then
    BuildRolls(Candidates[List.ItemIndex]);
end;

function TItemDlg.Execute(var Item: TItem): Boolean;
var
  I: Integer;
  Chosen: TItem;
  Roll: TRoll;
  Attr: TAttributeInfo;
  Ok, Cancel: TButton;
  SavedUid: Integer;
begin
  Result := False;
  SavedUid := Item.Uid;
  F := TForm.Create(nil);
  try
    F.Caption := 'Pièce de l''inventaire';
    F.Position := poScreenCenter;
    F.BorderStyle := bsDialog;
    F.ClientWidth := 720;
    F.ClientHeight := 560;
    Search := TEdit.Create(F);
    Search.Parent := F;
    Search.Left := 16;
    Search.Top := 12;
    Search.Width := 300;
    Search.OnChange := @SearchChange;
    List := TListBox.Create(F);
    List.Parent := F;
    List.Left := 16;
    List.Top := 44;
    List.Width := 300;
    List.Height := 240;
    List.OnClick := @ListClick;
    RollsHost := TScrollBox.Create(F);
    RollsHost.Parent := F;
    RollsHost.Left := 328;
    RollsHost.Top := 44;
    RollsHost.Width := 376;
    RollsHost.Height := 300;
    Talent := TComboBox.Create(F);
    Talent.Parent := F;
    Talent.Left := 16;
    Talent.Top := 312;
    Talent.Width := 300;
    with TLabel.Create(F) do
    begin
      Parent := F;
      Left := 16;
      Top := 292;
      Caption := 'Talent';
    end;
    Qty := TEdit.Create(F);
    Qty.Parent := F;
    Qty.Left := 16;
    Qty.Top := 360;
    Qty.Width := 60;
    Qty.Text := IntToStr(Item.Quantity);
    Fav := TCheckBox.Create(F);
    Fav.Parent := F;
    Fav.Left := 160;
    Fav.Top := 362;
    Fav.Width := 140;
    Fav.Caption := 'Favori';
    Fav.Checked := Item.Favourite;
    Notes := TEdit.Create(F);
    Notes.Parent := F;
    Notes.Left := 16;
    Notes.Top := 400;
    Notes.Width := 680;
    Notes.Text := Item.Notes;
    Ok := TButton.Create(F);
    Ok.Parent := F;
    Ok.Caption := 'Enregistrer';
    Ok.ModalResult := mrOk;
    Ok.Left := 480;
    Ok.Top := 512;
    Ok.Default := True;
    Cancel := TButton.Create(F);
    Cancel.Parent := F;
    Cancel.Caption := 'Annuler';
    Cancel.ModalResult := mrCancel;
    Cancel.Left := 592;
    Cancel.Top := 512;
    Cancel.Cancel := True;
    Search.Text := Item.Name;
    RefillList;
    if not Creating then
    begin
      BuildRolls(Item);
      ApplyExisting;
    end;
    if F.ShowModal <> mrOk then
      Exit;
    if Creating then
    begin
      if List.ItemIndex < 0 then
      begin
        ShowMessage('Choisissez une pièce de la base de référence.');
        Exit;
      end;
      Chosen := Candidates[List.ItemIndex];
      Chosen.Uid := 0;
    end
    else
    begin
      Chosen := Item;
      Chosen.Uid := SavedUid;
    end;
    Item := Chosen;
    Item.Quantity := StrToIntDef(Qty.Text, 1);
    if Item.Quantity < 1 then
      Item.Quantity := 1;
    Item.Favourite := Fav.Checked;
    Item.Notes := Notes.Text;
    Item.Talent := Talent.Text;
    SetLength(Item.Rolls, 0);
    for I := 0 to High(Editors) do
    begin
      if (Editors[I].Attr = nil) or (Editors[I].Attr.Text = '') then
        Continue;
      Roll := Default(TRoll);
      Roll.SlotKind := Editors[I].Kind;
      Roll.SlotIndex := Editors[I].Index;
      Roll.AttributeId := Editors[I].Attr.Text;
      Roll.Value := StrToFloatDef(StringReplace(Editors[I].Value.Text, ',', '.', [rfReplaceAll]), 0);
      Attr := Cat.AttributeById(Roll.AttributeId);
      if Attr.Id <> '' then
      begin
        Roll.StatId := Attr.StatId;
        Roll.IsPercent := Attr.IsPercent;
      end
      else
      begin
        Roll.StatId := Roll.AttributeId;
        Roll.IsPercent := True;
      end;
      SetLength(Item.Rolls, Length(Item.Rolls) + 1);
      Item.Rolls[High(Item.Rolls)] := Roll;
    end;
    Result := True;
  finally
    F.Free;
  end;
end;

function EditOwnedItem(Cat: TCatalog; var Item: TItem; const Creating: Boolean): Boolean;
var
  Dlg: TItemDlg;
begin
  Dlg := TItemDlg.Create;
  try
    Dlg.Cat := Cat;
    Dlg.Creating := Creating;
    Dlg.Source := Item;
    Result := Dlg.Execute(Item);
  finally
    Dlg.Free;
  end;
end;

end.
