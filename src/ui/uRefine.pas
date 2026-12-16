unit uRefine;

{ Affiner un build proposé : garder des pièces, comparer les remplacements,
  en écarter, puis réutiliser le build ou relancer la recherche. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, CheckLst,
  uModels, uCatalog, uOptimizer;

type
  TRefineOutcome = (roCancel, roUse, roRegenerate);

  TfrmRefine = class(TForm)
    lblSlots: TLabel;
    lblAlt: TLabel;
    lblScore: TLabel;
    lblDetail: TLabel;
    lbSlots: TCheckListBox;
    lbAlt: TListBox;
    btnReplace: TButton;
    btnExclude: TButton;
    btnRegenerate: TButton;
    btnUse: TButton;
    btnClose: TButton;
    procedure SlotSelect(Sender: TObject);
    procedure AltSelect(Sender: TObject);
    procedure ReplaceClick(Sender: TObject);
    procedure ExcludeClick(Sender: TObject);
  private
    FCat: TCatalog;
    FPool: TItemArray;
    FReq: TBuildRequest;
    FBuild: TLoadout;
    FAlternatives: TAlternativeArray;
    FExcluded: TStringList;
    function HasPiece(APos: Integer): Boolean;
    function PieceAt(APos: Integer): TItem;
    procedure PutPiece(APos: Integer; const It: TItem);
    function PieceCaption(const It: TItem): string;
    function SlotCaption(APos: Integer): string;
    procedure RefreshSlots;
    procedure RefreshAlternatives;
    procedure RefreshScore;
    { Reporte les cases cochées et les exclusions dans les réglages. }
    procedure StoreChoices(var Options: TBuildRequest);
  public
    { Build n'est modifié que pour roUse ; Options pour roUse et roRegenerate. }
    function Execute(Cat: TCatalog; const Pool: TItemArray; const Req: TBuildRequest;
      var Build: TLoadout; var Options: TBuildRequest): TRefineOutcome;
  end;

implementation

uses
  uScoring;

{$R *.lfm}

const
  SLOT_IDS: array[0..8] of string = ('mask', 'chest', 'backpack', 'gloves', 'holster',
    'knees', 'primary', 'secondary', 'sidearm');

function TfrmRefine.HasPiece(APos: Integer): Boolean;
begin
  case APos of
    6: Result := FBuild.HasPrimary;
    7: Result := FBuild.HasSecondary;
    8: Result := FBuild.HasSidearm;
  else
    Result := (APos >= 0) and (APos <= 5) and FBuild.Filled[APos];
  end;
end;

function TfrmRefine.PieceAt(APos: Integer): TItem;
begin
  case APos of
    6: Result := FBuild.Primary;
    7: Result := FBuild.Secondary;
    8: Result := FBuild.Sidearm;
  else
    Result := FBuild.Slots[APos];
  end;
end;

procedure TfrmRefine.PutPiece(APos: Integer; const It: TItem);
begin
  case APos of
    6:
      begin
        FBuild.Primary := It;
        FBuild.HasPrimary := True;
      end;
    7:
      begin
        FBuild.Secondary := It;
        FBuild.HasSecondary := True;
      end;
    8:
      begin
        FBuild.Sidearm := It;
        FBuild.HasSidearm := True;
      end;
  else
    FBuild.Slots[APos] := It;
    FBuild.Filled[APos] := True;
  end;
end;

function TfrmRefine.PieceCaption(const It: TItem): string;
begin
  Result := FCat.Localized(It.Name, It.NameFr);
  if It.IsExotic then
    Result := Result + ' (exotique)';
  if It.Talent <> '' then
    Result := Result + ' — ' + FCat.TalentCaption(It.Talent);
end;

function TfrmRefine.SlotCaption(APos: Integer): string;
begin
  Result := FrSlot(SLOT_IDS[APos]) + ' : ';
  if HasPiece(APos) then
    Result := Result + PieceCaption(PieceAt(APos))
  else
    Result := Result + '(vide)';
end;

procedure TfrmRefine.RefreshSlots;
var
  P: Integer;
begin
  for P := 0 to 8 do
    lbSlots.Items[P] := SlotCaption(P);
end;

procedure TfrmRefine.RefreshScore;
begin
  lblScore.Caption := 'Score du build : ' +
    FormatFloat('0.0', ScoreLoadout(FBuild, FCat, FReq, False).Total);
end;

procedure TfrmRefine.RefreshAlternatives;
var
  I, P: Integer;
  Line: string;
  Req: TBuildRequest;
begin
  lbAlt.Items.Clear;
  SetLength(FAlternatives, 0);
  lblDetail.Caption := '';
  P := lbSlots.ItemIndex;
  if (P < 0) or (P > 8) then
    Exit;
  Req := FReq;
  SetLength(Req.ExcludedRefs, Length(FReq.ExcludedRefs) + FExcluded.Count);
  for I := 0 to FExcluded.Count - 1 do
    Req.ExcludedRefs[Length(FReq.ExcludedRefs) + I] := FExcluded[I];
  Screen.Cursor := crHourGlass;
  try
    FAlternatives := FindAlternatives(FCat, FPool, Req, FBuild, P, 40);
  finally
    Screen.Cursor := crDefault;
  end;
  for I := 0 to High(FAlternatives) do
  begin
    Line := FormatFloat('+0.0;-0.0;0.0', FAlternatives[I].Delta) + '   ' +
      PieceCaption(FAlternatives[I].Item);
    if not FAlternatives[I].Respects then
      Line := Line + '   [hors contraintes]';
    lbAlt.Items.Add(Line);
  end;
  if lbAlt.Items.Count = 0 then
    lblDetail.Caption := 'Aucun autre choix possible à cet emplacement.';
end;

procedure TfrmRefine.SlotSelect(Sender: TObject);
begin
  RefreshAlternatives;
end;

procedure TfrmRefine.AltSelect(Sender: TObject);
var
  I, J: Integer;
  It: TItem;
  Info: string;
begin
  I := lbAlt.ItemIndex;
  if (I < 0) or (I > High(FAlternatives)) then
    Exit;
  It := FAlternatives[I].Item;
  if It.Kind = 'weapon' then
    Info := FrClass(It.WeaponClass)
  else if It.SetName <> '' then
    Info := FCat.Localized(It.SetName, It.SetNameFr)
  else
    Info := FCat.Localized(It.BrandName, It.BrandNameFr);
  for J := 0 to High(It.Rolls) do
  begin
    if Info <> '' then
      Info := Info + ' · ';
    Info := Info + '+' + FormatFloat('#,##0.##', It.Rolls[J].Value) + ' ' +
      FCat.StatCaption(It.Rolls[J].StatId);
  end;
  lblDetail.Caption := Info;
end;

procedure TfrmRefine.ReplaceClick(Sender: TObject);
var
  I, P: Integer;
begin
  I := lbAlt.ItemIndex;
  P := lbSlots.ItemIndex;
  if (I < 0) or (I > High(FAlternatives)) or (P < 0) then
    Exit;
  PutPiece(P, FAlternatives[I].Item);
  RefreshSlots;
  lbSlots.ItemIndex := P;
  RefreshScore;
  RefreshAlternatives;
end;

procedure TfrmRefine.ExcludeClick(Sender: TObject);
var
  I, P: Integer;
  Ref: string;
begin
  P := lbSlots.ItemIndex;
  if P < 0 then
    Exit;
  { La proposition sélectionnée, sinon la pièce en place. }
  I := lbAlt.ItemIndex;
  if (I >= 0) and (I <= High(FAlternatives)) then
    Ref := FAlternatives[I].Item.RefId
  else if HasPiece(P) then
  begin
    Ref := PieceAt(P).RefId;
    lbSlots.Checked[P] := False;
  end
  else
    Exit;
  if FExcluded.IndexOf(Ref) < 0 then
    FExcluded.Add(Ref);
  RefreshAlternatives;
  lblDetail.Caption := 'Pièce exclue des prochaines recherches (liste dans les réglages avancés).';
end;

procedure TfrmRefine.StoreChoices(var Options: TBuildRequest);
var
  P, I, N, Uid: Integer;
  Ref: string;
  Found: Boolean;
begin
  for P := 0 to 8 do
  begin
    Ref := '';
    Uid := 0;
    if lbSlots.Checked[P] and HasPiece(P) then
    begin
      Ref := PieceAt(P).RefId;
      if PieceAt(P).Uid > 0 then
        Uid := PieceAt(P).Uid;
    end;
    if P <= 5 then
    begin
      Options.LockedRef[P] := Ref;
      Options.LockedUid[P] := Uid;
    end
    else
      Options.LockedWeaponRef[P - 6] := Ref;
  end;
  for I := 0 to FExcluded.Count - 1 do
  begin
    Found := False;
    for N := 0 to High(Options.ExcludedRefs) do
      Found := Found or (Options.ExcludedRefs[N] = FExcluded[I]);
    if not Found then
    begin
      N := Length(Options.ExcludedRefs);
      SetLength(Options.ExcludedRefs, N + 1);
      Options.ExcludedRefs[N] := FExcluded[I];
    end;
  end;
end;

function TfrmRefine.Execute(Cat: TCatalog; const Pool: TItemArray; const Req: TBuildRequest;
  var Build: TLoadout; var Options: TBuildRequest): TRefineOutcome;
var
  P: Integer;
begin
  FCat := Cat;
  FPool := Pool;
  FReq := Req;
  FBuild := Build;
  FExcluded := TStringList.Create;
  try
    lbSlots.Items.Clear;
    for P := 0 to 8 do
    begin
      lbSlots.Items.Add(SlotCaption(P));
      if P <= 5 then
        lbSlots.Checked[P] := (Options.LockedRef[P] <> '') or (Options.LockedUid[P] <> 0)
      else
        lbSlots.Checked[P] := Options.LockedWeaponRef[P - 6] <> '';
    end;
    lbSlots.ItemIndex := 0;
    RefreshScore;
    RefreshAlternatives;
    case ShowModal of
      mrOk: Result := roUse;
      mrRetry: Result := roRegenerate;
    else
      Result := roCancel;
    end;
    if Result = roUse then
      Build := FBuild;
    if Result <> roCancel then
      StoreChoices(Options);
  finally
    FExcluded.Free;
  end;
end;

end.
