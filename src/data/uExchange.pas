unit uExchange;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, fpjson, jsonparser, uModels, uCatalog;

function InventoryToJson(const Items: array of TItem): string;
function InventoryFromJson(const Json: string; Cat: TCatalog): TItemArray;
procedure InventoryToCsv(const Items: array of TItem; const FileName: string);
function InventoryFromCsv(const FileName: string; Cat: TCatalog): TItemArray;

implementation

function RollJson(const R: TRoll): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('kind', R.SlotKind);
  Result.Add('index', R.SlotIndex);
  Result.Add('attribute', R.AttributeId);
  Result.Add('stat', R.StatId);
  Result.Add('value', R.Value);
  Result.Add('percent', R.IsPercent);
end;

function InventoryToJson(const Items: array of TItem): string;
var
  Root, Obj, Roll: TJSONObject;
  Arr, Rolls: TJSONArray;
  I, J: Integer;
begin
  Root := TJSONObject.Create;
  try
    Root.Add('version', 1);
    Arr := TJSONArray.Create;
    Root.Add('items', Arr);
    for I := 0 to High(Items) do
    begin
      Obj := TJSONObject.Create;
      Obj.Add('ref', Items[I].RefId);
      Obj.Add('kind', Items[I].Kind);
      Obj.Add('quantity', Items[I].Quantity);
      Obj.Add('favourite', Items[I].Favourite);
      Obj.Add('notes', Items[I].Notes);
      Obj.Add('talent', Items[I].Talent);
      Obj.Add('recal', Items[I].RecalSlot);
      Rolls := TJSONArray.Create;
      Obj.Add('rolls', Rolls);
      for J := 0 to High(Items[I].Rolls) do
      begin
        Roll := RollJson(Items[I].Rolls[J]);
        Rolls.Add(Roll);
      end;
      Arr.Add(Obj);
    end;
    Result := Root.FormatJSON;
  finally
    Root.Free;
  end;
end;

function InventoryFromJson(const Json: string; Cat: TCatalog): TItemArray;
var
  Root: TJSONData;
  Obj: TJSONObject;
  Arr, Rolls: TJSONArray;
  I, J, N: Integer;
  It: TItem;
  R: TRoll;
begin
  SetLength(Result, 0);
  Root := GetJSON(Json);
  try
    if not (Root is TJSONObject) then
      Exit;
    Arr := TJSONObject(Root).Arrays['items'];
    if Arr = nil then
      Exit;
    N := 0;
    for I := 0 to Arr.Count - 1 do
    begin
      Obj := Arr.Objects[I];
      It := EmptyItem;
      It.RefId := Obj.Get('ref', '');
      if (Cat <> nil) and (Cat.FindGear(It.RefId) >= 0) then
        It := Cat.Gear[Cat.FindGear(It.RefId)]
      else if (Cat <> nil) and (Cat.FindWeapon(It.RefId) >= 0) then
        It := Cat.Weapons[Cat.FindWeapon(It.RefId)];
      { Un identifiant inconnu donnerait une ligne fantôme dans l'inventaire. }
      if (Cat <> nil) and (Cat.FindGear(It.RefId) < 0) and (Cat.FindWeapon(It.RefId) < 0) then
        Continue;
      It.Uid := 0;
      It.Kind := Obj.Get('kind', It.Kind);
      It.Quantity := Obj.Get('quantity', 1);
      It.Favourite := Obj.Get('favourite', False);
      It.Notes := Obj.Get('notes', '');
      It.Talent := Obj.Get('talent', It.Talent);
      It.RecalSlot := Obj.Get('recal', '');
      SetLength(It.Rolls, 0);
      Rolls := Obj.Arrays['rolls'];
      if Rolls <> nil then
        for J := 0 to Rolls.Count - 1 do
        begin
          R := Default(TRoll);
          R.SlotKind := Rolls.Objects[J].Get('kind', '');
          R.SlotIndex := Rolls.Objects[J].Get('index', J + 1);
          R.AttributeId := Rolls.Objects[J].Get('attribute', '');
          R.StatId := Rolls.Objects[J].Get('stat', '');
          R.Value := Rolls.Objects[J].Get('value', Double(0));
          R.IsPercent := Rolls.Objects[J].Get('percent', True);
          if Cat <> nil then
            Cat.ResolveRoll(R);
          SetLength(It.Rolls, Length(It.Rolls) + 1);
          It.Rolls[High(It.Rolls)] := R;
        end;
      SetLength(Result, N + 1);
      Result[N] := It;
      Inc(N);
    end;
  finally
    Root.Free;
  end;
end;

procedure InventoryToCsv(const Items: array of TItem; const FileName: string);
var
  Lines: TStringList;
  I, J: Integer;
  Row, Rolls: string;
begin
  Lines := TStringList.Create;
  try
    Lines.Add('ref_id;kind;quantity;favourite;talent;recal;notes;rolls');
    for I := 0 to High(Items) do
    begin
      Rolls := '';
      for J := 0 to High(Items[I].Rolls) do
      begin
        if Rolls <> '' then
          Rolls := Rolls + '|';
        Rolls := Rolls + Items[I].Rolls[J].SlotKind + ':' + IntToStr(Items[I].Rolls[J].SlotIndex) +
          ':' + Items[I].Rolls[J].AttributeId + ':' +
          StringReplace(FormatFloat('0.###', Items[I].Rolls[J].Value), ',', '.', []);
      end;
      Row := Items[I].RefId + ';' + Items[I].Kind + ';' + IntToStr(Items[I].Quantity) + ';' +
        BoolToStr(Items[I].Favourite, '1', '0') + ';' + Items[I].Talent + ';' +
        Items[I].RecalSlot + ';' + StringReplace(Items[I].Notes, ';', ',', [rfReplaceAll]) + ';' + Rolls;
      Lines.Add(Row);
    end;
    Lines.SaveToFile(FileName);
  finally
    Lines.Free;
  end;
end;

function InventoryFromCsv(const FileName: string; Cat: TCatalog): TItemArray;
var
  Lines: TStringList;
  I, J, N, P: Integer;
  Cols, Parts: TStringArray;
  It: TItem;
  R: TRoll;
  Piece: string;
  Pct: Boolean;
begin
  SetLength(Result, 0);
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(FileName);
    N := 0;
    for I := 1 to Lines.Count - 1 do
    begin
      if Trim(Lines[I]) = '' then
        Continue;
      Cols := Lines[I].Split(';');
      if Length(Cols) < 2 then
        Continue;
      It := EmptyItem;
      It.RefId := Cols[0];
      if (Cat <> nil) and (Cat.FindGear(It.RefId) >= 0) then
        It := Cat.Gear[Cat.FindGear(It.RefId)]
      else if (Cat <> nil) and (Cat.FindWeapon(It.RefId) >= 0) then
        It := Cat.Weapons[Cat.FindWeapon(It.RefId)];
      It.Uid := 0;
      It.RefId := Cols[0];
      if Length(Cols) > 1 then
        It.Kind := Cols[1];
      if Length(Cols) > 2 then
        It.Quantity := StrToIntDef(Cols[2], 1);
      if Length(Cols) > 3 then
        It.Favourite := Cols[3] = '1';
      if Length(Cols) > 4 then
        It.Talent := Cols[4];
      if Length(Cols) > 5 then
        It.RecalSlot := Cols[5];
      if Length(Cols) > 6 then
        It.Notes := Cols[6];
      SetLength(It.Rolls, 0);
      if (Length(Cols) > 7) and (Cols[7] <> '') then
      begin
        Parts := Cols[7].Split('|');
        for J := 0 to High(Parts) do
        begin
          Piece := Parts[J];
          R := Default(TRoll);
          P := Pos(':', Piece);
          if P = 0 then
            Continue;
          R.SlotKind := Copy(Piece, 1, P - 1);
          Delete(Piece, 1, P);
          P := Pos(':', Piece);
          R.SlotIndex := StrToIntDef(Copy(Piece, 1, P - 1), 1);
          Delete(Piece, 1, P);
          P := Pos(':', Piece);
          R.AttributeId := Copy(Piece, 1, P - 1);
          Delete(Piece, 1, P);
          if not TryParseNumber(Piece, R.Value, Pct) then
            R.Value := 0;
          if Cat <> nil then
            Cat.ResolveRoll(R);
          SetLength(It.Rolls, Length(It.Rolls) + 1);
          It.Rolls[High(It.Rolls)] := R;
        end;
      end;
      SetLength(Result, N + 1);
      Result[N] := It;
      Inc(N);
    end;
  finally
    Lines.Free;
  end;
end;

end.
