unit uRepo;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, sqldb, uDatabase, uCatalog, uModels;

function LoadCatalog(Session: TDbSession): TCatalog;
function LoadInventory(Session: TDbSession; Cat: TCatalog): TItemArray;
procedure SaveOwned(Session: TDbSession; var Item: TItem);
procedure DeleteOwned(Session: TDbSession; Uid: Integer);
function CountOf(Session: TDbSession; const TableName: string): Integer;
function MetaValue(Session: TDbSession; const Key: string): string;

type
  TBuildListRow = record
    Id: Integer;
    Name: string;
    Objective: string;
    Score: Double;
    Favourite: Boolean;
  end;
  TBuildList = array of TBuildListRow;

function SaveBuild(Session: TDbSession; const BuildName: string; const L: TLoadout;
  const Sc: TScore; const Req: TBuildRequest; FromReference: Boolean): Integer;
procedure DeleteBuild(Session: TDbSession; BuildId: Integer);
procedure LoadBuild(Session: TDbSession; Cat: TCatalog; BuildId: Integer;
  out L: TLoadout; out Sc: TScore; out Req: TBuildRequest; out BuildName, Summary: string);
function ListBuilds(Session: TDbSession): TBuildList;
{ Notes d'un build (source, saison, conseils) ; vide pour un build généré. }
function BuildNotes(Session: TDbSession; BuildId: Integer): string;

implementation

uses
  Classes, db, uScoring;

function FieldStr(Q: TSQLQuery; const Name: string): string;
begin
  if Q.FieldByName(Name).IsNull then
    Result := ''
  else
    Result := Q.FieldByName(Name).AsString;
end;

function FieldBool(Q: TSQLQuery; const Name: string): Boolean;
begin
  if Q.FieldByName(Name).IsNull then
    Result := False
  else
    Result := Q.FieldByName(Name).AsBoolean;
end;

function OpenQuery(Session: TDbSession; const SQL: string): TSQLQuery;
begin
  Result := TSQLQuery.Create(nil);
  Result.DataBase := Session.Conn;
  Result.Transaction := Session.Tran;
  Result.SQL.Text := SQL;
  Result.Open;
end;

function LoadCatalog(Session: TDbSession): TCatalog;
var
  Q, Slots: TSQLQuery;
  S: TStatInfo;
  A: TAttributeInfo;
  B: TBrand;
  G: TGearSetInfo;
  Bonus: TBonus;
  T: TTalentInfo;
  E: TTalentEffect;
  M: TTalentModifier;
  It: TItem;
  Spec: TSlotSpec;
  GM: TGearModInfo;
  WM: TWeaponModInfo;
  Sk: TSkillInfo;
  Sp: TSpecInfo;
  Node: TSpecNode;
  P: TSpecPassive;
  Au: TAugmentInfo;
  Idx: TStringList;
  At: Integer;
begin
  Result := TCatalog.Create;
  Session.Start;
  Idx := TStringList.Create;
  Idx.Sorted := True;
  Q := nil;
  Slots := nil;
  try
    Result.SourceNote := '';
    Q := OpenQuery(Session,
      'SELECT id, name_en, name_fr FROM ref_stats ORDER BY id');
    while not Q.Eof do
    begin
      S.Id := Q.FieldByName('id').AsString;
      S.NameEn := Q.FieldByName('name_en').AsString;
      S.NameFr := Q.FieldByName('name_fr').AsString;
      Result.AddStat(S);
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session,
      'SELECT id, stat_id, range_min, range_max, is_percent, compatibility, category FROM ref_attributes');
    while not Q.Eof do
    begin
      A := Default(TAttributeInfo);
      A.Id := Q.FieldByName('id').AsString;
      A.StatId := Q.FieldByName('stat_id').AsString;
      A.RangeMin := Q.FieldByName('range_min').AsFloat;
      A.RangeMax := Q.FieldByName('range_max').AsFloat;
      A.IsPercent := FieldBool(Q, 'is_percent');
      A.Compatibility := FieldStr(Q, 'compatibility');
      A.Category := FieldStr(Q, 'category');
      Result.AddAttribute(A);
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session, 'SELECT id, name, name_fr, default_core FROM ref_brands ORDER BY name');
    while not Q.Eof do
    begin
      B.Id := Q.FieldByName('id').AsString;
      B.Name := Q.FieldByName('name').AsString;
      B.NameFr := FieldStr(Q, 'name_fr');
      B.DefaultCore := Q.FieldByName('default_core').AsString;
      Result.AddBrand(B);
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session,
      'SELECT id, name, name_fr, default_core, talent_4pc FROM ref_gear_sets ORDER BY name');
    while not Q.Eof do
    begin
      G.Id := Q.FieldByName('id').AsString;
      G.Name := Q.FieldByName('name').AsString;
      G.NameFr := FieldStr(Q, 'name_fr');
      G.DefaultCore := Q.FieldByName('default_core').AsString;
      G.Talent4 := FieldStr(Q, 'talent_4pc');
      Result.AddSet(G);
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session,
      'SELECT owner_kind, owner_id, pieces, stat_id, amount, is_percent, talent_name FROM ref_bonuses');
    while not Q.Eof do
    begin
      Bonus := Default(TBonus);
      Bonus.OwnerKind := Q.FieldByName('owner_kind').AsString;
      Bonus.OwnerId := Q.FieldByName('owner_id').AsString;
      Bonus.Pieces := Q.FieldByName('pieces').AsInteger;
      Bonus.StatId := FieldStr(Q, 'stat_id');
      if Q.FieldByName('amount').IsNull then
        Bonus.Amount := 0
      else
        Bonus.Amount := Q.FieldByName('amount').AsFloat;
      if Q.FieldByName('is_percent').IsNull then
        Bonus.IsPercent := True
      else
        Bonus.IsPercent := FieldBool(Q, 'is_percent');
      Bonus.TalentName := FieldStr(Q, 'talent_name');
      Result.AddBonus(Bonus);
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session,
      'SELECT id, name, name_fr, kind, compatibility, description_en, description_fr, description_loc_fr FROM ref_talents');
    while not Q.Eof do
    begin
      T.Id := Q.FieldByName('id').AsString;
      T.Name := Q.FieldByName('name').AsString;
      T.NameFr := FieldStr(Q, 'name_fr');
      T.Kind := Q.FieldByName('kind').AsString;
      T.Compatibility := FieldStr(Q, 'compatibility');
      T.DescriptionEn := FieldStr(Q, 'description_en');
      T.DescriptionFr := FieldStr(Q, 'description_fr');
      T.DescriptionLocFr := FieldStr(Q, 'description_loc_fr');
      Result.AddTalent(T);
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session,
      'SELECT talent_name, effect_id, bucket, stat_id, amount, uptime, requires_ally FROM ref_talent_effects');
    while not Q.Eof do
    begin
      E.TalentName := Q.FieldByName('talent_name').AsString;
      E.EffectId := Q.FieldByName('effect_id').AsString;
      E.Bucket := Q.FieldByName('bucket').AsString;
      E.StatId := Q.FieldByName('stat_id').AsString;
      E.Amount := Q.FieldByName('amount').AsFloat;
      E.Uptime := Q.FieldByName('uptime').AsFloat;
      E.RequiresAlly := FieldBool(Q, 'requires_ally');
      Result.AddEffect(E);
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session,
      'SELECT source_talent, target_effect_id, scale_amount, scale_uptime FROM ref_talent_modifiers');
    while not Q.Eof do
    begin
      M.SourceTalent := Q.FieldByName('source_talent').AsString;
      M.TargetEffectId := Q.FieldByName('target_effect_id').AsString;
      M.ScaleAmount := Q.FieldByName('scale_amount').AsFloat;
      M.ScaleUptime := Q.FieldByName('scale_uptime').AsFloat;
      Result.AddModifier(M);
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session,
      'SELECT id, name, name_fr, slot, brand_id, gear_set_id, is_named, is_exotic FROM ref_gear ORDER BY name');
    while not Q.Eof do
    begin
      It := EmptyItem;
      It.Kind := 'gear';
      It.RefId := Q.FieldByName('id').AsString;
      It.Name := Q.FieldByName('name').AsString;
      It.NameFr := FieldStr(Q, 'name_fr');
      It.Slot := Q.FieldByName('slot').AsString;
      It.BrandId := FieldStr(Q, 'brand_id');
      It.SetId := FieldStr(Q, 'gear_set_id');
      It.IsNamed := FieldBool(Q, 'is_named');
      It.IsExotic := FieldBool(Q, 'is_exotic');
      if It.BrandId <> '' then
      begin
        It.BrandName := Result.BrandById(It.BrandId).Name;
        It.BrandNameFr := Result.BrandById(It.BrandId).NameFr;
      end;
      if It.SetId <> '' then
      begin
        It.SetName := Result.SetById(It.SetId).Name;
        It.SetNameFr := Result.SetById(It.SetId).NameFr;
      end;
      Result.AddGear(It);
      Idx.AddObject(It.RefId, TObject(PtrInt(High(Result.Gear))));
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session,
      'SELECT id, name, name_fr, weapon_class, family, slot_type, is_named, is_exotic, base_damage, base_rpm, ' +
      'base_mag, base_reload, optimal_range, base_hsd FROM ref_weapons ORDER BY name');
    while not Q.Eof do
    begin
      It := EmptyItem;
      It.Kind := 'weapon';
      It.RefId := Q.FieldByName('id').AsString;
      It.Name := Q.FieldByName('name').AsString;
      It.NameFr := FieldStr(Q, 'name_fr');
      It.WeaponClass := Q.FieldByName('weapon_class').AsString;
      It.SlotType := Q.FieldByName('slot_type').AsString;
      It.IsNamed := FieldBool(Q, 'is_named');
      It.IsExotic := FieldBool(Q, 'is_exotic');
      It.BaseDamage := Q.FieldByName('base_damage').AsFloat;
      It.Rpm := Q.FieldByName('base_rpm').AsFloat;
      It.Mag := Q.FieldByName('base_mag').AsFloat;
      It.ReloadTime := Q.FieldByName('base_reload').AsFloat;
      It.BaseHsd := Q.FieldByName('base_hsd').AsFloat;
      It.Notes := FieldStr(Q, 'family');
      Result.AddWeapon(It);
      Idx.AddObject(It.RefId, TObject(PtrInt(100000 + High(Result.Weapons))));
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Slots := OpenQuery(Session,
      'SELECT item_id, slot_kind, slot_index, spec FROM ref_item_slots ORDER BY item_id, slot_kind, slot_index');
    while not Slots.Eof do
    begin
      At := Idx.IndexOf(Slots.FieldByName('item_id').AsString);
      if At >= 0 then
      begin
        Spec.Kind := Slots.FieldByName('slot_kind').AsString;
        Spec.Index := Slots.FieldByName('slot_index').AsInteger;
        Spec.Spec := Slots.FieldByName('spec').AsString;
        if PtrInt(Idx.Objects[At]) >= 100000 then
        begin
          At := PtrInt(Idx.Objects[At]) - 100000;
          SetLength(Result.Weapons[At].Specs, Length(Result.Weapons[At].Specs) + 1);
          Result.Weapons[At].Specs[High(Result.Weapons[At].Specs)] := Spec;
          if (Spec.Kind = 'talent') and (Pos('fixed:', LowerCase(Spec.Spec)) = 1) then
            Result.Weapons[At].Talent := Copy(Spec.Spec, 7, MaxInt);
        end
        else
        begin
          At := PtrInt(Idx.Objects[At]);
          SetLength(Result.Gear[At].Specs, Length(Result.Gear[At].Specs) + 1);
          Result.Gear[At].Specs[High(Result.Gear[At].Specs)] := Spec;
          if (Spec.Kind = 'talent') and (Pos('fixed:', LowerCase(Spec.Spec)) = 1) then
            Result.Gear[At].Talent := Copy(Spec.Spec, 7, MaxInt);
        end;
      end;
      Slots.Next;
    end;
    Slots.Free;
    Slots := nil;

    Q := OpenQuery(Session, 'SELECT id, stat_id, range_min, range_max, is_percent, category FROM ref_gear_mods');
    while not Q.Eof do
    begin
      GM.Id := Q.FieldByName('id').AsString;
      GM.StatId := Q.FieldByName('stat_id').AsString;
      GM.RangeMin := Q.FieldByName('range_min').AsFloat;
      GM.RangeMax := Q.FieldByName('range_max').AsFloat;
      GM.IsPercent := FieldBool(Q, 'is_percent');
      GM.Category := FieldStr(Q, 'category');
      Result.AddGearMod(GM);
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session,
      'SELECT id, name, name_fr, category, compatibility, stat_id, amount, is_percent FROM ref_weapon_mods');
    while not Q.Eof do
    begin
      WM.Id := Q.FieldByName('id').AsString;
      WM.Name := Q.FieldByName('name').AsString;
      WM.NameFr := FieldStr(Q, 'name_fr');
      WM.Category := FieldStr(Q, 'category');
      WM.Compatibility := FieldStr(Q, 'compatibility');
      WM.StatId := FieldStr(Q, 'stat_id');
      WM.Amount := Q.FieldByName('amount').AsFloat;
      WM.IsPercent := FieldBool(Q, 'is_percent');
      Result.AddWeaponMod(WM);
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session, 'SELECT id, name, name_fr, family FROM ref_skills ORDER BY family, name');
    while not Q.Eof do
    begin
      Sk.Id := Q.FieldByName('id').AsString;
      Sk.Name := Q.FieldByName('name').AsString;
      Sk.NameFr := FieldStr(Q, 'name_fr');
      Sk.Family := FieldStr(Q, 'family');
      Result.AddSkill(Sk);
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session, 'SELECT id, name, passive_note FROM ref_specializations ORDER BY name');
    while not Q.Eof do
    begin
      Sp.Id := Q.FieldByName('id').AsString;
      Sp.Name := Q.FieldByName('name').AsString;
      Sp.Note := FieldStr(Q, 'passive_note');
      Result.AddSpec(Sp);
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session,
      'SELECT spec_id, name, node_type, parent_name, description_en, max_tier FROM ref_spec_nodes');
    while not Q.Eof do
    begin
      Node.SpecId := Q.FieldByName('spec_id').AsString;
      Node.Name := Q.FieldByName('name').AsString;
      Node.NodeType := FieldStr(Q, 'node_type');
      Node.ParentName := FieldStr(Q, 'parent_name');
      Node.Description := FieldStr(Q, 'description_en');
      Node.MaxTier := Q.FieldByName('max_tier').AsInteger;
      Result.AddSpecNode(Node);
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session, 'SELECT spec_id, stat_id, amount, is_percent FROM ref_spec_passives');
    while not Q.Eof do
    begin
      P.SpecId := Q.FieldByName('spec_id').AsString;
      P.StatId := Q.FieldByName('stat_id').AsString;
      P.Amount := Q.FieldByName('amount').AsFloat;
      P.IsPercent := FieldBool(Q, 'is_percent');
      Result.AddSpecPassive(P);
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session, 'SELECT id, name, description_en, min_value, max_value, is_percent FROM ref_augments');
    while not Q.Eof do
    begin
      Au.Id := Q.FieldByName('id').AsString;
      Au.Name := Q.FieldByName('name').AsString;
      Au.Description := FieldStr(Q, 'description_en');
      Au.MinValue := Q.FieldByName('min_value').AsFloat;
      Au.MaxValue := Q.FieldByName('max_value').AsFloat;
      Au.IsPercent := FieldBool(Q, 'is_percent');
      Result.AddAugment(Au);
      Q.Next;
    end;
    Q.Free;
    Q := nil;

    Q := OpenQuery(Session, 'SELECT meta_key, meta_value FROM ref_meta');
    while not Q.Eof do
    begin
      if Q.FieldByName('meta_key').AsString = 'source_note' then
        Result.SourceNote := Q.FieldByName('meta_value').AsString;
      Q.Next;
    end;
    Q.Free;
    Q := nil;
    Result.Seal;
    Session.Commit;
  finally
    Slots.Free;
    Q.Free;
    Idx.Free;
  end;
end;

procedure CopyTemplate(const Src: TItem; var Dst: TItem);
begin
  Dst.RefId := Src.RefId;
  Dst.Name := Src.Name;
  Dst.NameFr := Src.NameFr;
  Dst.Kind := Src.Kind;
  Dst.Slot := Src.Slot;
  Dst.BrandId := Src.BrandId;
  Dst.BrandName := Src.BrandName;
  Dst.BrandNameFr := Src.BrandNameFr;
  Dst.SetId := Src.SetId;
  Dst.SetName := Src.SetName;
  Dst.SetNameFr := Src.SetNameFr;
  Dst.IsNamed := Src.IsNamed;
  Dst.IsExotic := Src.IsExotic;
  Dst.WeaponClass := Src.WeaponClass;
  Dst.SlotType := Src.SlotType;
  Dst.BaseDamage := Src.BaseDamage;
  Dst.Rpm := Src.Rpm;
  Dst.Mag := Src.Mag;
  Dst.ReloadTime := Src.ReloadTime;
  Dst.BaseHsd := Src.BaseHsd;
  Dst.Specs := Src.Specs;
end;

function TemplateOf(Cat: TCatalog; const RefId: string): TItem;
var
  I: Integer;
begin
  Result := EmptyItem;
  if Cat = nil then
    Exit;
  I := Cat.FindGear(RefId);
  if I >= 0 then
    Exit(Cat.Gear[I]);
  I := Cat.FindWeapon(RefId);
  if I >= 0 then
    Exit(Cat.Weapons[I]);
end;

function LoadInventory(Session: TDbSession; Cat: TCatalog): TItemArray;
var
  Q, R: TSQLQuery;
  N, At: Integer;
  Map: TStringList;
  Roll: TRoll;
begin
  SetLength(Result, 0);
  Session.Start;
  Map := TStringList.Create;
  Map.Sorted := True;
  Q := nil;
  R := nil;
  try
    Q := OpenQuery(Session,
      'SELECT id, ref_id, item_kind, quantity, favourite, notes, talent_name, recal_slot FROM owned_items ORDER BY id');
    N := 0;
    while not Q.Eof do
    begin
      SetLength(Result, N + 1);
      Result[N] := TemplateOf(Cat, Q.FieldByName('ref_id').AsString);
      Result[N].Uid := Q.FieldByName('id').AsInteger;
      Result[N].RefId := Q.FieldByName('ref_id').AsString;
      Result[N].Kind := Q.FieldByName('item_kind').AsString;
      Result[N].Quantity := Q.FieldByName('quantity').AsInteger;
      Result[N].Favourite := FieldBool(Q, 'favourite');
      Result[N].Notes := FieldStr(Q, 'notes');
      Result[N].Talent := FieldStr(Q, 'talent_name');
      Result[N].RecalSlot := FieldStr(Q, 'recal_slot');
      if Result[N].Name = '' then
        Result[N].Name := Result[N].RefId;
      SetLength(Result[N].Rolls, 0);
      Map.AddObject(IntToStr(Result[N].Uid), TObject(PtrInt(N)));
      Inc(N);
      Q.Next;
    end;
    Q.Free;
    Q := nil;
    R := OpenQuery(Session,
      'SELECT owned_id, slot_kind, slot_index, attribute_id, value_num FROM owned_rolls ORDER BY owned_id, slot_kind, slot_index');
    while not R.Eof do
    begin
      At := Map.IndexOf(R.FieldByName('owned_id').AsString);
      if At >= 0 then
      begin
        At := PtrInt(Map.Objects[At]);
        Roll := Default(TRoll);
        Roll.SlotKind := R.FieldByName('slot_kind').AsString;
        Roll.SlotIndex := R.FieldByName('slot_index').AsInteger;
        Roll.AttributeId := R.FieldByName('attribute_id').AsString;
        Roll.Value := R.FieldByName('value_num').AsFloat;
        if Cat <> nil then
          Cat.ResolveRoll(Roll);
        SetLength(Result[At].Rolls, Length(Result[At].Rolls) + 1);
        Result[At].Rolls[High(Result[At].Rolls)] := Roll;
      end;
      R.Next;
    end;
    Session.Commit;
  finally
    R.Free;
    Q.Free;
    Map.Free;
  end;
end;

procedure WriteRolls(Session: TDbSession; Uid: Integer; const Item: TItem);
var
  Q: TSQLQuery;
  I: Integer;
begin
  Q := TSQLQuery.Create(nil);
  try
    Q.DataBase := Session.Conn;
    Q.Transaction := Session.Tran;
    Q.SQL.Text := 'DELETE FROM owned_rolls WHERE owned_id = :id';
    Q.ParamByName('id').AsInteger := Uid;
    Q.ExecSQL;
    Q.SQL.Text :=
      'INSERT INTO owned_rolls (owned_id, slot_kind, slot_index, attribute_id, value_num) ' +
      'VALUES (:o, :k, :i, :a, :v)';
    for I := 0 to High(Item.Rolls) do
    begin
      Q.ParamByName('o').AsInteger := Uid;
      Q.ParamByName('k').AsString := Item.Rolls[I].SlotKind;
      Q.ParamByName('i').AsInteger := Item.Rolls[I].SlotIndex;
      Q.ParamByName('a').AsString := Item.Rolls[I].AttributeId;
      Q.ParamByName('v').AsFloat := Item.Rolls[I].Value;
      Q.ExecSQL;
    end;
  finally
    Q.Free;
  end;
end;

procedure SaveOwned(Session: TDbSession; var Item: TItem);
var
  Q: TSQLQuery;
begin
  Session.Start;
  Q := TSQLQuery.Create(nil);
  try
    Q.DataBase := Session.Conn;
    Q.Transaction := Session.Tran;
    if Item.Uid <= 0 then
    begin
      Q.SQL.Text :=
        'INSERT INTO owned_items (ref_id, item_kind, quantity, favourite, notes, talent_name, recal_slot) ' +
        'VALUES (:r, :k, :q, :f, :n, :t, :c) RETURNING id';
      Q.ParamByName('r').AsString := Item.RefId;
      Q.ParamByName('k').AsString := Item.Kind;
      Q.ParamByName('q').AsInteger := Item.Quantity;
      Q.ParamByName('f').AsBoolean := Item.Favourite;
      Q.ParamByName('n').AsString := Item.Notes;
      Q.ParamByName('t').AsString := Item.Talent;
      Q.ParamByName('c').AsString := Item.RecalSlot;
      Q.Open;
      Item.Uid := Q.Fields[0].AsInteger;
      Q.Close;
    end
    else
    begin
      Q.SQL.Text :=
        'UPDATE owned_items SET ref_id = :r, item_kind = :k, quantity = :q, favourite = :f, ' +
        'notes = :n, talent_name = :t, recal_slot = :c WHERE id = :id';
      Q.ParamByName('r').AsString := Item.RefId;
      Q.ParamByName('k').AsString := Item.Kind;
      Q.ParamByName('q').AsInteger := Item.Quantity;
      Q.ParamByName('f').AsBoolean := Item.Favourite;
      Q.ParamByName('n').AsString := Item.Notes;
      Q.ParamByName('t').AsString := Item.Talent;
      Q.ParamByName('c').AsString := Item.RecalSlot;
      Q.ParamByName('id').AsInteger := Item.Uid;
      Q.ExecSQL;
    end;
    WriteRolls(Session, Item.Uid, Item);
    Session.Commit;
  except
    Session.Rollback;
    Q.Free;
    raise;
  end;
  Q.Free;
end;

procedure DeleteOwned(Session: TDbSession; Uid: Integer);
var
  Q: TSQLQuery;
begin
  Session.Start;
  Q := TSQLQuery.Create(nil);
  try
    Q.DataBase := Session.Conn;
    Q.Transaction := Session.Tran;
    Q.SQL.Text := 'DELETE FROM owned_items WHERE id = :id';
    Q.ParamByName('id').AsInteger := Uid;
    Q.ExecSQL;
    Session.Commit;
  except
    Session.Rollback;
    Q.Free;
    raise;
  end;
  Q.Free;
end;

function CountOf(Session: TDbSession; const TableName: string): Integer;
var
  Q: TSQLQuery;
begin
  Session.Start;
  Q := TSQLQuery.Create(nil);
  try
    Q.DataBase := Session.Conn;
    Q.Transaction := Session.Tran;
    Q.SQL.Text := 'SELECT COUNT(*) FROM ' + TableName;
    Q.Open;
    Result := Q.Fields[0].AsInteger;
    Q.Close;
    Session.Commit;
  finally
    Q.Free;
  end;
end;

function MetaValue(Session: TDbSession; const Key: string): string;
var
  Q: TSQLQuery;
begin
  Result := '';
  Session.Start;
  Q := TSQLQuery.Create(nil);
  try
    Q.DataBase := Session.Conn;
    Q.Transaction := Session.Tran;
    Q.SQL.Text := 'SELECT meta_value FROM ref_meta WHERE meta_key = :k';
    Q.ParamByName('k').AsString := Key;
    Q.Open;
    if not Q.Eof then
      Result := Q.Fields[0].AsString;
    Q.Close;
    Session.Commit;
  finally
    Q.Free;
  end;
end;

function SummaryText(const Sc: TScore): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Sc.Lines) do
  begin
    if Result <> '' then
      Result := Result + LineEnding;
    Result := Result + Sc.Lines[I];
  end;
end;

function SaveBuild(Session: TDbSession; const BuildName: string; const L: TLoadout;
  const Sc: TScore; const Req: TBuildRequest; FromReference: Boolean): Integer;
var
  Q: TSQLQuery;
  I: Integer;

  procedure BindSlot(const ASlot: string; const AItem: TItem; AHas: Boolean);
  var
    K: Integer;
  begin
    if not AHas then
      Exit;
    Q.SQL.Text :=
      'INSERT INTO saved_build_slots (build_id, slot, owned_id, ref_id, talent_name, label) ' +
      'VALUES (:b, :s, :o, :r, :t, :l)';
    Q.ParamByName('b').AsInteger := Result;
    Q.ParamByName('s').AsString := ASlot;
    if AItem.Uid > 0 then
      Q.ParamByName('o').AsInteger := AItem.Uid
    else
      Q.ParamByName('o').Clear;
    Q.ParamByName('r').AsString := AItem.RefId;
    Q.ParamByName('t').AsString := AItem.Talent;
    Q.ParamByName('l').AsString := AItem.Name;
    Q.ExecSQL;
    Q.SQL.Text :=
      'INSERT INTO saved_build_rolls (build_id, slot, slot_kind, slot_index, attribute_id, value_num) ' +
      'VALUES (:b, :s, :k, :i, :a, :v)';
    for K := 0 to High(AItem.Rolls) do
    begin
      Q.ParamByName('b').AsInteger := Result;
      Q.ParamByName('s').AsString := ASlot;
      Q.ParamByName('k').AsString := AItem.Rolls[K].SlotKind;
      Q.ParamByName('i').AsInteger := AItem.Rolls[K].SlotIndex;
      Q.ParamByName('a').AsString := AItem.Rolls[K].AttributeId;
      Q.ParamByName('v').AsFloat := AItem.Rolls[K].Value;
      Q.ExecSQL;
    end;
  end;

begin
  Session.Start;
  Q := TSQLQuery.Create(nil);
  try
    Q.DataBase := Session.Conn;
    Q.Transaction := Session.Tran;
    Q.SQL.Text :=
      'INSERT INTO saved_builds (name, objective, score, dps_part, tank_part, skill_part, util_part, ' +
      'notes, favourite, source_mode, specialization, skill_1, skill_2, use_watch, in_group, ' +
      'w_dps, w_tank, w_skill, w_util, summary_text, use_best_mods, hs_cap, no_synergy) VALUES (' +
      ':name, :obj, :score, :dps, :tank, :skill, :util, :notes, FALSE, :src, :spec, :sk1, :sk2, ' +
      ':watch, :grp, :wd, :wt, :ws, :wu, :sum, :mods, :hs, :nosyn) RETURNING id';
    Q.ParamByName('name').AsString := BuildName;
    Q.ParamByName('obj').AsString := Req.Objective;
    Q.ParamByName('score').AsFloat := Sc.Total;
    Q.ParamByName('dps').AsFloat := Sc.DpsPart;
    Q.ParamByName('tank').AsFloat := Sc.TankPart;
    Q.ParamByName('skill').AsFloat := Sc.SkillPart;
    Q.ParamByName('util').AsFloat := Sc.UtilPart;
    Q.ParamByName('notes').AsString := '';
    if FromReference then
      Q.ParamByName('src').AsString := 'reference'
    else
      Q.ParamByName('src').AsString := 'inventory';
    Q.ParamByName('spec').AsString := Req.Specialization;
    Q.ParamByName('sk1').AsString := L.Skill1;
    Q.ParamByName('sk2').AsString := L.Skill2;
    Q.ParamByName('watch').AsBoolean := Req.UseWatch;
    Q.ParamByName('grp').AsBoolean := Req.InGroup;
    Q.ParamByName('wd').AsFloat := Req.WDps;
    Q.ParamByName('wt').AsFloat := Req.WTank;
    Q.ParamByName('ws').AsFloat := Req.WSkill;
    Q.ParamByName('wu').AsFloat := Req.WUtil;
    Q.ParamByName('sum').AsString := SummaryText(Sc);
    Q.ParamByName('mods').AsBoolean := Req.UseBestWeaponMods;
    Q.ParamByName('hs').AsInteger := Req.HeadshotCapPct;
    Q.ParamByName('nosyn').AsBoolean := Req.NoSynergy;
    Q.Open;
    Result := Q.Fields[0].AsInteger;
    Q.Close;
    for I := 0 to 5 do
      BindSlot(GEAR_SLOT_IDS[I], L.Slots[I], L.Filled[I]);
    BindSlot('primary', L.Primary, L.HasPrimary);
    BindSlot('secondary', L.Secondary, L.HasSecondary);
    BindSlot('sidearm', L.Sidearm, L.HasSidearm);
    Session.Commit;
  except
    Session.Rollback;
    Q.Free;
    raise;
  end;
  Q.Free;
end;

procedure DeleteBuild(Session: TDbSession; BuildId: Integer);
var
  Q: TSQLQuery;
begin
  Session.Start;
  Q := TSQLQuery.Create(nil);
  try
    Q.DataBase := Session.Conn;
    Q.Transaction := Session.Tran;
    Q.SQL.Text := 'DELETE FROM saved_builds WHERE id = :id';
    Q.ParamByName('id').AsInteger := BuildId;
    Q.ExecSQL;
    Session.Commit;
  except
    Session.Rollback;
    Q.Free;
    raise;
  end;
  Q.Free;
end;

function BuildNotes(Session: TDbSession; BuildId: Integer): string;
var
  Q: TSQLQuery;
begin
  Result := '';
  Session.Start;
  Q := TSQLQuery.Create(nil);
  try
    Q.DataBase := Session.Conn;
    Q.Transaction := Session.Tran;
    Q.SQL.Text := 'SELECT notes FROM saved_builds WHERE id = :id';
    Q.ParamByName('id').AsInteger := BuildId;
    Q.Open;
    if not Q.Eof then
      Result := FieldStr(Q, 'notes');
    Q.Close;
    Session.Commit;
  finally
    Q.Free;
  end;
end;

function ListBuilds(Session: TDbSession): TBuildList;
var
  Q: TSQLQuery;
  N: Integer;
begin
  SetLength(Result, 0);
  Session.Start;
  Q := TSQLQuery.Create(nil);
  try
    Q.DataBase := Session.Conn;
    Q.Transaction := Session.Tran;
    Q.SQL.Text := 'SELECT id, name, objective, score, favourite FROM saved_builds ORDER BY id DESC';
    Q.Open;
    N := 0;
    while not Q.Eof do
    begin
      SetLength(Result, N + 1);
      Result[N].Id := Q.FieldByName('id').AsInteger;
      Result[N].Name := Q.FieldByName('name').AsString;
      Result[N].Objective := Q.FieldByName('objective').AsString;
      Result[N].Score := Q.FieldByName('score').AsFloat;
      Result[N].Favourite := FieldBool(Q, 'favourite');
      Inc(N);
      Q.Next;
    end;
    Q.Close;
    Session.Commit;
  finally
    Q.Free;
  end;
end;

procedure LoadBuild(Session: TDbSession; Cat: TCatalog; BuildId: Integer;
  out L: TLoadout; out Sc: TScore; out Req: TBuildRequest; out BuildName, Summary: string);
var
  Q: TSQLQuery;
  Slot: string;
  Idx: Integer;
  It: TItem;
  Roll: TRoll;
begin
  L := EmptyLoadout;
  Sc := Default(TScore);
  Req := DefaultRequest;
  BuildName := '';
  Summary := '';
  Session.Start;
  Q := TSQLQuery.Create(nil);
  try
    Q.DataBase := Session.Conn;
    Q.Transaction := Session.Tran;
    Q.SQL.Text :=
      'SELECT name, objective, score, dps_part, tank_part, skill_part, util_part, specialization, ' +
      'skill_1, skill_2, use_watch, in_group, w_dps, w_tank, w_skill, w_util, summary_text, use_best_mods, hs_cap, no_synergy ' +
      'FROM saved_builds WHERE id = :id';
    Q.ParamByName('id').AsInteger := BuildId;
    Q.Open;
    if Q.Eof then
    begin
      Q.Close;
      Session.Commit;
      Exit;
    end;
    BuildName := Q.FieldByName('name').AsString;
    Req.Objective := Q.FieldByName('objective').AsString;
    Req.Specialization := FieldStr(Q, 'specialization');
    Req.UseWatch := FieldBool(Q, 'use_watch');
    Req.InGroup := FieldBool(Q, 'in_group');
    Req.WDps := Q.FieldByName('w_dps').AsFloat;
    Req.WTank := Q.FieldByName('w_tank').AsFloat;
    Req.WSkill := Q.FieldByName('w_skill').AsFloat;
    Req.WUtil := Q.FieldByName('w_util').AsFloat;
    Req.UseBestWeaponMods := FieldBool(Q, 'use_best_mods');
    Req.HeadshotCapPct := Q.FieldByName('hs_cap').AsInteger;
    Req.NoSynergy := FieldBool(Q, 'no_synergy');
    { Les builds enregistrés par la 1.0 portaient les poids DPS quel que soit l'objectif. }
    ApplyObjectivePreset(Req);
    Sc.Total := Q.FieldByName('score').AsFloat;
    Sc.DpsPart := Q.FieldByName('dps_part').AsFloat;
    Sc.TankPart := Q.FieldByName('tank_part').AsFloat;
    Sc.SkillPart := Q.FieldByName('skill_part').AsFloat;
    Sc.UtilPart := Q.FieldByName('util_part').AsFloat;
    Summary := FieldStr(Q, 'summary_text');
    L.Skill1 := FieldStr(Q, 'skill_1');
    L.Skill2 := FieldStr(Q, 'skill_2');
    L.Specialization := Req.Specialization;
    Q.Close;

    Q.SQL.Text :=
      'SELECT slot, owned_id, ref_id, talent_name, label FROM saved_build_slots WHERE build_id = :id';
    Q.ParamByName('id').AsInteger := BuildId;
    Q.Open;
    while not Q.Eof do
    begin
      Slot := Q.FieldByName('slot').AsString;
      It := TemplateOf(Cat, FieldStr(Q, 'ref_id'));
      It.RefId := FieldStr(Q, 'ref_id');
      It.Talent := FieldStr(Q, 'talent_name');
      if FieldStr(Q, 'label') <> '' then
        It.Name := FieldStr(Q, 'label');
      if not Q.FieldByName('owned_id').IsNull then
        It.Uid := Q.FieldByName('owned_id').AsInteger;
      SetLength(It.Rolls, 0);
      Idx := GearSlotIndex(Slot);
      if Idx >= 0 then
      begin
        L.Slots[Idx] := It;
        L.Filled[Idx] := True;
      end
      else if Slot = 'primary' then
      begin
        L.Primary := It;
        L.HasPrimary := True;
      end
      else if Slot = 'secondary' then
      begin
        L.Secondary := It;
        L.HasSecondary := True;
      end
      else if Slot = 'sidearm' then
      begin
        L.Sidearm := It;
        L.HasSidearm := True;
      end;
      Q.Next;
    end;
    Q.Close;

    Q.SQL.Text :=
      'SELECT slot, slot_kind, slot_index, attribute_id, value_num FROM saved_build_rolls WHERE build_id = :id';
    Q.ParamByName('id').AsInteger := BuildId;
    Q.Open;
    while not Q.Eof do
    begin
      Slot := Q.FieldByName('slot').AsString;
      Roll := Default(TRoll);
      Roll.SlotKind := Q.FieldByName('slot_kind').AsString;
      Roll.SlotIndex := Q.FieldByName('slot_index').AsInteger;
      Roll.AttributeId := Q.FieldByName('attribute_id').AsString;
      Roll.Value := Q.FieldByName('value_num').AsFloat;
      if Cat <> nil then
        Cat.ResolveRoll(Roll);
      Idx := GearSlotIndex(Slot);
      if Idx >= 0 then
      begin
        SetLength(L.Slots[Idx].Rolls, Length(L.Slots[Idx].Rolls) + 1);
        L.Slots[Idx].Rolls[High(L.Slots[Idx].Rolls)] := Roll;
      end
      else if Slot = 'primary' then
      begin
        SetLength(L.Primary.Rolls, Length(L.Primary.Rolls) + 1);
        L.Primary.Rolls[High(L.Primary.Rolls)] := Roll;
      end
      else if Slot = 'secondary' then
      begin
        SetLength(L.Secondary.Rolls, Length(L.Secondary.Rolls) + 1);
        L.Secondary.Rolls[High(L.Secondary.Rolls)] := Roll;
      end
      else if Slot = 'sidearm' then
      begin
        SetLength(L.Sidearm.Rolls, Length(L.Sidearm.Rolls) + 1);
        L.Sidearm.Rolls[High(L.Sidearm.Rolls)] := Roll;
      end;
      Q.Next;
    end;
    Q.Close;
    Session.Commit;
  finally
    Q.Free;
  end;
end;

end.
