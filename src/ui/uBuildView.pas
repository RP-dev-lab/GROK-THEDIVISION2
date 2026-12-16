unit uBuildView;

{ Fiche visuelle d'un build : cartes d'équipement et d'armes, totaux,
  bonus de marques et d'ensembles, talents. Tout est dessiné sur le canevas,
  sans dépendance externe. La hauteur du contrôle suit son contenu : il se
  place dans une TScrollBox, aligné en haut. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Graphics, Controls, Forms, LCLType, LCLIntf,
  uModels, uCatalog;

type
  TStatTone = (stRed, stBlue, stYellow, stNeutral);

  TBuildPalette = record
    Bg, Card, Border, Row, Text, Muted, Accent: TColor;
  end;

  TBuildView = class(TCustomControl)
  private
    FCat: TCatalog;
    FLoadout: TLoadout;
    FScore: TScore;
    FReq: TBuildRequest;
    FTitle: string;
    FNote: string;
    FHasBuild: Boolean;
    FEmptyText: TStringList;
    FDark: Boolean;
    FPal: TBuildPalette;
    FMeasure: TBitmap;
    FCanvas: TCanvas;   { canevas actif : celui du contrôle ou celui de mesure }
    FDraw: Boolean;
    FLastWidth: Integer;
    FSizing: Boolean;
    FTarget: TCanvas;   { canevas externe pendant RenderTo }
    FTargetH: Integer;
    procedure SetDark(Value: Boolean);
    function Px(V: Integer): Integer;
    procedure UseFont(SizePt: Integer; Bold: Boolean; AColor: TColor);
    function TextW(const S: string): Integer;
    function TextH: Integer;
    procedure Txt(X, Y: Integer; const S: string);
    procedure TxtRight(Right, Y: Integer; const S: string);
    procedure Box(const R: TRect; Fill, Edge: TColor);
    function Badge(X, Y: Integer; const S: string; AColor: TColor): Integer;
    function Wrap(const S: string; MaxW, MaxLines: Integer): TStringList;
    function Ellipsis(const S: string; MaxW: Integer): string;
    function ToneColor(T: TStatTone): TColor;
    function StatTone(const StatId: string): TStatTone;
    function RollTone(const R: TRoll): TStatTone;
    function RollMax(const R: TRoll): Double;
    function ValueText(V: Double; Pct: Boolean): string;
    function RarityColor(const It: TItem): TColor;
    function RarityText(const It: TItem): string;
    function TalentText(const TalentName: string): string;
    function SlotTag(const Kind: string): string;
    function SynergyLines(X, Y, W: Integer; const Talent, HeldClass, OtherClass: string): Integer;
    procedure WeaponClasses(const SlotId: string; out Held, Other: string);
    function StatRow(X, Y, W: Integer; Tone: TStatTone; const ATag, ACaption, Value, MaxText: string): Integer;
    function SectionTitle(X, Y: Integer; const S: string): Integer;
    function ItemCard(X, Y, W, H: Integer; const SlotId: string; const It: TItem; Filled: Boolean): Integer;
    function ScoreCard(X, Y, W: Integer): Integer;
    function KeyStatsCard(X, Y, W: Integer): Integer;
    function SumCard(X, Y, W: Integer): Integer;
    function BonusCard(X, Y, W: Integer): Integer;
    function TalentCard(X, Y, W: Integer): Integer;
    function Layout(AWidth: Integer; Draw: Boolean): Integer;
  protected
    procedure Paint; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ShowBuild(Cat: TCatalog; const L: TLoadout; const Sc: TScore;
      const Req: TBuildRequest; const Title, Note: string);
    procedure ShowEmpty(const Lines: string);
    procedure UpdateHeight;
    { Dessine la fiche sur un canevas externe (export en image). Renvoie la hauteur. }
    function ContentHeight(AWidth: Integer): Integer;
    procedure RenderTo(ACanvas: TCanvas; AWidth, AHeight: Integer);
    function SaveToPng(const FileName: string; AWidth: Integer): Boolean;
    property HasBuild: Boolean read FHasBuild;
    property Dark: Boolean read FDark write SetDark;
  end;

implementation

uses
  LazUTF8, uSynergy;

const
  CARD_MIN_W = 230;
  SIDE_W = 300;
  SET_TALENT_PIECES = 4;

{ ---------- outils ---------- }

constructor TBuildView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FEmptyText := TStringList.Create;
  FMeasure := TBitmap.Create;
  FMeasure.SetSize(8, 8);
  FCanvas := FMeasure.Canvas;
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  SetDark(False);
  Height := 200;
end;

destructor TBuildView.Destroy;
begin
  FEmptyText.Free;
  FMeasure.Free;
  inherited Destroy;
end;

procedure TBuildView.SetDark(Value: Boolean);
begin
  FDark := Value;
  if Value then
  begin
    FPal.Bg := RGBToColor(22, 22, 26);
    FPal.Card := RGBToColor(32, 32, 38);
    FPal.Border := RGBToColor(58, 58, 66);
    FPal.Row := RGBToColor(42, 42, 49);
    FPal.Text := RGBToColor(236, 236, 240);
    FPal.Muted := RGBToColor(150, 150, 162);
    FPal.Accent := RGBToColor(255, 128, 48);
  end
  else
  begin
    FPal.Bg := RGBToColor(232, 232, 235);
    FPal.Card := clWhite;
    FPal.Border := RGBToColor(205, 205, 212);
    FPal.Row := RGBToColor(244, 244, 247);
    FPal.Text := RGBToColor(28, 28, 34);
    FPal.Muted := RGBToColor(108, 108, 120);
    FPal.Accent := RGBToColor(214, 90, 18);
  end;
  Color := FPal.Bg;
  Invalidate;
end;

function TBuildView.Px(V: Integer): Integer;
begin
  Result := Scale96ToScreen(V);
end;

procedure TBuildView.UseFont(SizePt: Integer; Bold: Boolean; AColor: TColor);
begin
  FCanvas.Font.Name := Font.Name;
  FCanvas.Font.Size := SizePt;
  if Bold then
    FCanvas.Font.Style := [fsBold]
  else
    FCanvas.Font.Style := [];
  FCanvas.Font.Color := AColor;
end;

function TBuildView.TextW(const S: string): Integer;
begin
  Result := FCanvas.TextWidth(S);
end;

function TBuildView.TextH: Integer;
begin
  Result := FCanvas.TextHeight('Éjg');
end;

procedure TBuildView.Txt(X, Y: Integer; const S: string);
begin
  if not FDraw then
    Exit;
  FCanvas.Brush.Style := bsClear;
  FCanvas.TextOut(X, Y, S);
end;

procedure TBuildView.TxtRight(Right, Y: Integer; const S: string);
begin
  Txt(Right - TextW(S), Y, S);
end;

procedure TBuildView.Box(const R: TRect; Fill, Edge: TColor);
begin
  if not FDraw then
    Exit;
  FCanvas.Brush.Style := bsSolid;
  FCanvas.Brush.Color := Fill;
  FCanvas.Pen.Color := Edge;
  FCanvas.Pen.Width := 1;
  FCanvas.RoundRect(R.Left, R.Top, R.Right, R.Bottom, Px(8), Px(8));
end;

{ Petite étiquette encadrée ; renvoie sa largeur. }
function TBuildView.Badge(X, Y: Integer; const S: string; AColor: TColor): Integer;
var
  R: TRect;
begin
  UseFont(7, True, AColor);
  Result := TextW(S) + Px(10);
  if FDraw then
  begin
    R := Rect(X, Y, X + Result, Y + TextH + Px(2));
    FCanvas.Brush.Style := bsClear;
    FCanvas.Pen.Color := AColor;
    FCanvas.RoundRect(R.Left, R.Top, R.Right, R.Bottom, Px(4), Px(4));
    Txt(X + Px(5), Y + Px(1), S);
  end;
end;

function TBuildView.Ellipsis(const S: string; MaxW: Integer): string;
var
  T: string;
begin
  if TextW(S) <= MaxW then
    Exit(S);
  T := S;
  while (Length(T) > 1) and (TextW(T + '…') > MaxW) do
    T := UTF8Copy(T, 1, UTF8Length(T) - 1);
  Result := T + '…';
end;

{ Découpe un texte en lignes de largeur MaxW (police active). }
function TBuildView.Wrap(const S: string; MaxW, MaxLines: Integer): TStringList;
var
  Paras: TStringList;
  P, I: Integer;
  Words: TStringArray;
  Line, Candidate: string;
begin
  Result := TStringList.Create;
  Paras := TStringList.Create;
  try
    Paras.Text := StringReplace(S, '\n', LineEnding, [rfReplaceAll]);
    for P := 0 to Paras.Count - 1 do
    begin
      if Trim(Paras[P]) = '' then
        Continue;
      Words := Trim(Paras[P]).Split([' ']);
      Line := '';
      for I := 0 to High(Words) do
      begin
        if Line = '' then
          Candidate := Words[I]
        else
          Candidate := Line + ' ' + Words[I];
        if (Line <> '') and (TextW(Candidate) > MaxW) then
        begin
          Result.Add(Line);
          Line := Words[I];
        end
        else
          Line := Candidate;
      end;
      if Line <> '' then
        Result.Add(Ellipsis(Line, MaxW));
    end;
  finally
    Paras.Free;
  end;
  if (MaxLines > 0) and (Result.Count > MaxLines) then
  begin
    while Result.Count > MaxLines do
      Result.Delete(Result.Count - 1);
    Result[MaxLines - 1] := Ellipsis(Result[MaxLines - 1] + ' …', MaxW);
  end;
end;

function TBuildView.ToneColor(T: TStatTone): TColor;
begin
  case T of
    stRed: Result := RGBToColor(222, 64, 64);
    stBlue: Result := RGBToColor(56, 132, 232);
    stYellow: Result := RGBToColor(232, 182, 36);
  else
    Result := FPal.Muted;
  end;
end;

function CategoryTone(const Category: string): TStatTone;
begin
  if SameText(Category, 'offensive') then
    Result := stRed
  else if SameText(Category, 'defensive') then
    Result := stBlue
  else if SameText(Category, 'skill') or SameText(Category, 'utility') then
    Result := stYellow
  else
    Result := stNeutral;
end;

function TBuildView.StatTone(const StatId: string): TStatTone;
var
  I: Integer;
begin
  Result := stNeutral;
  if (StatId = 'weapon-damage') or (Pos('-damage', StatId) > 0) and
     (Pos('skill', StatId) = 0) then
    Result := stRed;
  if FCat = nil then
    Exit;
  for I := 0 to High(FCat.Attributes) do
    if FCat.Attributes[I].StatId = StatId then
    begin
      { Les attributs secondaires d'arme portent « skill » pour la maniabilité :
        on ne garde que les catégories des pièces d'armure. }
      if Pos('gear', FCat.Attributes[I].Id) > 0 then
        Exit(CategoryTone(FCat.Attributes[I].Category));
    end;
  for I := 0 to High(FCat.GearMods) do
    if FCat.GearMods[I].StatId = StatId then
      Exit(CategoryTone(FCat.GearMods[I].Category));
  if Pos('skill', StatId) > 0 then
    Result := stYellow;
end;

function TBuildView.RollTone(const R: TRoll): TStatTone;
var
  A: TAttributeInfo;
begin
  A := FCat.AttributeById(R.AttributeId);
  if (A.Id <> '') and (Pos('gear', A.Id) > 0) then
    Exit(CategoryTone(A.Category));
  Result := StatTone(R.StatId);
end;

function TBuildView.RollMax(const R: TRoll): Double;
var
  A: TAttributeInfo;
  M: TGearModInfo;
begin
  Result := 0;
  if R.AttributeId = '' then
    Exit;
  A := FCat.AttributeById(R.AttributeId);
  if A.Id <> '' then
    Exit(A.RangeMax);
  M := FCat.GearModById(R.AttributeId);
  if M.Id <> '' then
    Result := M.RangeMax;
end;

function TBuildView.ValueText(V: Double; Pct: Boolean): string;
begin
  if Pct then
    Result := FormatFloat('0.##', V) + ' %'
  else if Abs(V) >= 1000 then
    Result := FormatFloat('#,##0', V)
  else
    Result := FormatFloat('0.##', V);
end;

function TBuildView.RarityColor(const It: TItem): TColor;
begin
  if It.IsExotic then
    Result := RGBToColor(240, 96, 40)
  else if It.SetId <> '' then
    Result := RGBToColor(46, 180, 110)
  else if It.IsNamed then
    Result := RGBToColor(214, 160, 30)
  else
    Result := RGBToColor(226, 190, 60);
end;

function TBuildView.RarityText(const It: TItem): string;
begin
  if It.IsExotic then
    Result := 'EXOTIQUE'
  else if It.SetId <> '' then
    Result := 'ENSEMBLE'
  else if It.IsNamed then
    Result := 'NOMMÉ'
  else
    Result := 'HAUT DE GAMME';
end;

function TBuildView.TalentText(const TalentName: string): string;
var
  Info: TTalentInfo;
begin
  Result := '';
  if (FCat = nil) or (TalentName = '') then
    Exit;
  Info := FCat.TalentByName(TalentName);
  if SameText(FCat.Lang, 'fr') then
  begin
    if Trim(Info.DescriptionLocFr) <> '' then
      Exit(Info.DescriptionLocFr);
    if Trim(Info.DescriptionFr) <> '' then
      Exit(Info.DescriptionFr);
  end;
  if Trim(Info.DescriptionEn) <> '' then
    Result := Info.DescriptionEn
  else if Trim(Info.DescriptionLocFr) <> '' then
    Result := Info.DescriptionLocFr
  else
    Result := Info.DescriptionFr;
end;

function TBuildView.SlotTag(const Kind: string): string;
begin
  if Kind = 'mod' then Exit('MOD');
  if Kind = 'optics' then Exit('OPTIQUE');
  if Kind = 'magazine' then Exit('CHARGEUR');
  if Kind = 'muzzle' then Exit('BOUCHE');
  if Kind = 'underbarrel' then Exit('SOUS CANON');
  Result := '';
end;

{ Classe tenue quand le talent joue : l'arme elle-même pour un talent d'arme,
  l'arme principale pour un talent d'armure. }
procedure TBuildView.WeaponClasses(const SlotId: string; out Held, Other: string);
begin
  Held := '';
  Other := '';
  if SlotId = 'secondary' then
  begin
    if FLoadout.HasSecondary then Held := FLoadout.Secondary.WeaponClass;
    if FLoadout.HasPrimary then Other := FLoadout.Primary.WeaponClass;
  end
  else if SlotId = 'sidearm' then
  begin
    if FLoadout.HasSidearm then Held := FLoadout.Sidearm.WeaponClass;
  end
  else
  begin
    if FLoadout.HasPrimary then Held := FLoadout.Primary.WeaponClass;
    if FLoadout.HasSecondary then Other := FLoadout.Secondary.WeaponClass;
  end;
end;

{ Explique en une ou deux lignes si le talent profite du build ou s'il est freiné. }
function TBuildView.SynergyLines(X, Y, W: Integer; const Talent, HeldClass, OtherClass: string): Integer;
var
  Ctx: TSynergyContext;
  F: Double;
  Note, Head: string;
  Lines: TStringList;
  I, P, Cy: Integer;
  Col: TColor;
begin
  Result := 0;
  if (Talent = '') or (FCat = nil) or not FScore.SynEnabled then
    Exit;
  Ctx := Default(TSynergyContext);
  Ctx.Enabled := True;
  Ctx.WeaponClass := HeldClass;
  Ctx.SecondClass := OtherClass;
  Ctx.CritChance := FScore.SynCritChance;
  Ctx.SkillTier := FScore.SynSkillTier;
  if FScore.SynSources and 1 <> 0 then Include(Ctx.Sources, ssStatus);
  if FScore.SynSources and 2 <> 0 then Include(Ctx.Sources, ssPulse);
  if FScore.SynSources and 4 <> 0 then Include(Ctx.Sources, ssBonusArmor);
  F := SynergyFactor(Talent, Ctx);
  Note := SynergyNote(Talent, '', Ctx);
  if Note = '' then
    Exit;
  P := Pos(' : ', Note);
  if P > 0 then
    Note := Copy(Note, P + 3, MaxInt);
  if F > 1 then
  begin
    Col := RGBToColor(46, 170, 100);
    Head := Format('▲ ×%s — ', [FormatFloat('0.##', F)]);
  end
  else if F <= 0 then
  begin
    Col := RGBToColor(220, 70, 60);
    Head := '✕ ';
  end
  else
  begin
    Col := RGBToColor(220, 140, 40);
    Head := Format('▼ ×%s — ', [FormatFloat('0.##', F)]);
  end;
  UseFont(8, True, Col);
  Lines := Wrap(Head + Note, W, 3);
  try
    Cy := Y + Px(3);
    for I := 0 to Lines.Count - 1 do
    begin
      Txt(X, Cy, Lines[I]);
      Inc(Cy, TextH);
    end;
  finally
    Lines.Free;
  end;
  Result := Cy - Y;
end;

{ ---------- briques ---------- }

{ Ligne d'attribut : pastille de couleur, libellé, valeur (et maximum). }
function TBuildView.StatRow(X, Y, W: Integer; Tone: TStatTone;
  const ATag, ACaption, Value, MaxText: string): Integer;
var
  H, Cx, Right, Dot: Integer;
begin
  UseFont(9, False, FPal.Text);
  H := TextH + Px(10);
  Result := H;
  if not FDraw then
    Exit;
  Box(Rect(X, Y, X + W, Y + H), FPal.Row, FPal.Row);
  Cx := X + Px(8);
  Dot := Px(9);
  if ATag = '' then
  begin
    FCanvas.Brush.Style := bsSolid;
    FCanvas.Brush.Color := ToneColor(Tone);
    FCanvas.Pen.Color := ToneColor(Tone);
    FCanvas.Rectangle(Cx, Y + (H - Dot) div 2, Cx + Dot, Y + (H - Dot) div 2 + Dot);
    Inc(Cx, Dot + Px(8));
  end
  else
  begin
    UseFont(7, True, FPal.Muted);
    Txt(Cx, Y + (H - TextH) div 2, ATag);
    Inc(Cx, TextW(ATag) + Px(8));
  end;
  { valeur à droite, maximum en gris après une barre oblique }
  Right := X + W - Px(8);
  if MaxText <> '' then
  begin
    UseFont(8, False, FPal.Muted);
    TxtRight(Right, Y + (H - TextH) div 2 + Px(1), '/' + MaxText);
    Dec(Right, TextW('/' + MaxText));
  end;
  UseFont(9, True, FPal.Text);
  TxtRight(Right, Y + (H - TextH) div 2, Value);
  Dec(Right, TextW(Value) + Px(8));
  UseFont(9, False, FPal.Text);
  Txt(Cx, Y + (H - TextH) div 2, Ellipsis(ACaption, Right - Cx));
end;

function TBuildView.SectionTitle(X, Y: Integer; const S: string): Integer;
begin
  UseFont(14, True, FPal.Text);
  Txt(X, Y, S);
  Result := TextH + Px(10);
end;

{ Carte d'une pièce. H = 0 : mesure seulement. Renvoie la hauteur utile. }
function TBuildView.ItemCard(X, Y, W, H: Integer; const SlotId: string;
  const It: TItem; Filled: Boolean): Integer;
var
  Pad, Cy, Bx, I, RowH: Integer;
  Inner: Integer;
  Rare: TColor;
  Sub, MaxT, RollTag, Desc, Held, Other: string;
  Lines: TStringList;
  M: Double;
begin
  Pad := Px(12);
  Inner := W - 2 * Pad;
  if FDraw and (H > 0) then
  begin
    Box(Rect(X, Y, X + W, Y + H), FPal.Card, FPal.Border);
    if Filled then
    begin
      FCanvas.Brush.Style := bsSolid;
      FCanvas.Brush.Color := RarityColor(It);
      FCanvas.Pen.Color := RarityColor(It);
      FCanvas.Rectangle(X + Px(6), Y, X + W - Px(6), Y + Px(3));
    end;
  end;
  Cy := Y + Pad;
  { emplacement + rareté }
  UseFont(7, True, FPal.Muted);
  Txt(X + Pad, Cy + Px(1), UTF8UpperCase(FrSlot(SlotId)));
  Bx := X + Pad + TextW(UTF8UpperCase(FrSlot(SlotId))) + Px(8);
  if Filled then
  begin
    Rare := RarityColor(It);
    Bx := Bx + Badge(Bx, Cy, RarityText(It), Rare) + Px(4);
    if It.IsNamed and It.IsExotic then
      Badge(Bx, Cy, 'NOMMÉ', RGBToColor(214, 160, 30));
  end;
  UseFont(7, True, FPal.Muted);
  Inc(Cy, TextH + Px(8));
  if not Filled then
  begin
    UseFont(10, False, FPal.Muted);
    Txt(X + Pad, Cy, 'Emplacement vide');
    Inc(Cy, TextH + Pad);
    Exit(Cy - Y);
  end;
  { nom et marque }
  UseFont(11, True, FPal.Text);
  Txt(X + Pad, Cy, Ellipsis(FCat.Localized(It.Name, It.NameFr), Inner));
  Inc(Cy, TextH + Px(2));
  if It.Kind = 'weapon' then
    Sub := FrClass(It.WeaponClass)
  else if It.SetId <> '' then
    Sub := FCat.Localized(It.SetName, It.SetNameFr)
  else
    Sub := FCat.Localized(It.BrandName, It.BrandNameFr);
  if Sub <> '' then
  begin
    UseFont(9, False, FPal.Muted);
    Txt(X + Pad, Cy, Ellipsis(Sub, Inner));
    Inc(Cy, TextH);
  end;
  Inc(Cy, Px(10));
  { attributs }
  for I := 0 to High(It.Rolls) do
  begin
    MaxT := '';
    M := RollMax(It.Rolls[I]);
    if (M > 0) and (It.Rolls[I].Value < M - 0.0001) then
      MaxT := ValueText(M, It.Rolls[I].IsPercent);
    RollTag := SlotTag(It.Rolls[I].SlotKind);
    RowH := StatRow(X + Pad, Cy, Inner, RollTone(It.Rolls[I]), RollTag,
      FCat.StatCaption(It.Rolls[I].StatId),
      ValueText(It.Rolls[I].Value, It.Rolls[I].IsPercent), MaxT);
    Inc(Cy, RowH + Px(4));
  end;
  { talent }
  if It.Talent <> '' then
  begin
    Inc(Cy, Px(6));
    if FDraw then
    begin
      FCanvas.Pen.Color := FPal.Border;
      FCanvas.Line(X + Pad, Cy, X + W - Pad, Cy);
    end;
    Inc(Cy, Px(8));
    UseFont(10, True, FPal.Accent);
    Txt(X + Pad, Cy, Ellipsis(FCat.TalentCaption(It.Talent), Inner));
    Inc(Cy, TextH + Px(2));
    Desc := TalentText(It.Talent);
    if Desc <> '' then
    begin
      UseFont(8, False, FPal.Muted);
      Lines := Wrap(Desc, Inner, 5);
      try
        for I := 0 to Lines.Count - 1 do
        begin
          Txt(X + Pad, Cy, Lines[I]);
          Inc(Cy, TextH);
        end;
      finally
        Lines.Free;
      end;
    end;
    WeaponClasses(SlotId, Held, Other);
    Inc(Cy, SynergyLines(X + Pad, Cy, Inner, It.Talent, Held, Other));
  end;
  Inc(Cy, Pad);
  Result := Cy - Y;
end;

{ ---------- colonne des totaux ---------- }

function TBuildView.ScoreCard(X, Y, W: Integer): Integer;
const
  NAMES: array[0..3] of string = ('Dégâts', 'Tank', 'Compétence', 'Utilité');
  CoreTone: array[0..2] of TStatTone = (stRed, stBlue, stYellow);
var
  Pad, Cy, I, BarW, Lw, Fill: Integer;
  Parts: array[0..3] of Double;
  Tones: array[0..3] of TColor;
  Peak: Double;
  Cores: array[0..2] of Integer;
  Cx, Chip: Integer;
  S: string;
  H: Integer;
begin
  Pad := Px(14);
  Parts[0] := FScore.DpsPart;
  Parts[1] := FScore.TankPart;
  Parts[2] := FScore.SkillPart;
  Parts[3] := FScore.UtilPart;
  Tones[0] := ToneColor(stRed);
  Tones[1] := ToneColor(stBlue);
  Tones[2] := ToneColor(stYellow);
  Tones[3] := FPal.Muted;
  Cores[0] := FScore.RedCores;
  Cores[1] := FScore.BlueCores;
  Cores[2] := FScore.YellowCores;
  { mesure }
  UseFont(8, False, FPal.Text);
  H := Pad + Px(18) + Px(34) + Px(10) + 4 * (TextH + Px(10)) + Px(8) + Px(26) + Pad;
  Result := H;
  if not FDraw then
    Exit;
  Box(Rect(X, Y, X + W, Y + H), FPal.Card, FPal.Border);
  Cy := Y + Pad;
  UseFont(8, True, FPal.Muted);
  Txt(X + Pad, Cy, 'SCORE DU BUILD');
  Inc(Cy, Px(18));
  UseFont(22, True, FPal.Accent);
  Txt(X + Pad, Cy - Px(4), FormatFloat('0.0', FScore.Total));
  Inc(Cy, Px(34) + Px(10));
  Peak := 0;
  for I := 0 to 3 do
    Peak := Max(Peak, Abs(Parts[I]));
  if Peak <= 0 then
    Peak := 1;
  UseFont(8, False, FPal.Text);
  Lw := 0;
  for I := 0 to 3 do
    Lw := Max(Lw, TextW(NAMES[I]));
  BarW := W - 2 * Pad - Lw - Px(60);
  for I := 0 to 3 do
  begin
    UseFont(8, False, FPal.Text);
    Txt(X + Pad, Cy, NAMES[I]);
    FCanvas.Brush.Style := bsSolid;
    FCanvas.Brush.Color := FPal.Row;
    FCanvas.Pen.Color := FPal.Row;
    FCanvas.Rectangle(X + Pad + Lw + Px(8), Cy + Px(3), X + Pad + Lw + Px(8) + BarW, Cy + TextH - Px(3));
    Fill := Round(BarW * Max(0, Parts[I]) / Peak);
    if Fill > 0 then
    begin
      FCanvas.Brush.Color := Tones[I];
      FCanvas.Pen.Color := Tones[I];
      FCanvas.Rectangle(X + Pad + Lw + Px(8), Cy + Px(3), X + Pad + Lw + Px(8) + Fill, Cy + TextH - Px(3));
    end;
    UseFont(8, True, FPal.Text);
    TxtRight(X + W - Pad, Cy, FormatFloat('0.0', Parts[I]));
    Inc(Cy, TextH + Px(10));
  end;
  Inc(Cy, Px(8));
  { attributs principaux : un carré par cœur, comme « 2 rouge · 4 bleu » }
  UseFont(8, True, FPal.Muted);
  Txt(X + Pad, Cy + Px(4), 'CŒURS');
  Cx := X + Pad + TextW('CŒURS') + Px(10);
  Chip := Px(22);
  for I := 0 to 2 do
  begin
    FCanvas.Brush.Style := bsSolid;
    FCanvas.Brush.Color := ToneColor(CoreTone[I]);
    FCanvas.Pen.Color := ToneColor(CoreTone[I]);
    FCanvas.RoundRect(Cx, Cy, Cx + Chip + Px(14), Cy + Chip, Px(6), Px(6));
    UseFont(9, True, clWhite);
    S := IntToStr(Cores[I]);
    Txt(Cx + (Chip + Px(14) - TextW(S)) div 2, Cy + (Chip - TextH) div 2, S);
    Inc(Cx, Chip + Px(14) + Px(6));
  end;
end;

function TBuildView.KeyStatsCard(X, Y, W: Integer): Integer;
var
  Pad, Cy, Start: Integer;

  procedure Row(Tone: TStatTone; const ACaption, Value: string);
  begin
    Inc(Cy, StatRow(X + Pad, Cy, W - 2 * Pad, Tone, '', ACaption, Value, '') + Px(4));
  end;

begin
  Pad := Px(14);
  Start := Y;
  Cy := Y + Pad;
  { premier passage pour la hauteur, second pour le dessin }
  if FDraw then
  begin
    FDraw := False;
    Result := KeyStatsCard(X, Y, W);
    FDraw := True;
    Box(Rect(X, Y, X + W, Y + Result), FPal.Card, FPal.Border);
  end;
  UseFont(8, True, FPal.Muted);
  Txt(X + Pad, Cy, 'STATISTIQUES CLÉS');
  Inc(Cy, TextH + Px(8));
  Row(stRed, 'DPS soutenu', FormatFloat('#,##0', FScore.SustainDps));
  Row(stRed, 'DPS en rafale', FormatFloat('#,##0', FScore.BurstDps));
  Row(stRed, FCat.StatCaption('weapon-damage'), ValueText(FScore.WeaponDamage, True));
  Row(stRed, FCat.StatCaption('critical-hit-chance'), ValueText(FScore.CritChance, True));
  Row(stRed, FCat.StatCaption('critical-hit-damage'), ValueText(FScore.CritDamage, True));
  Row(stRed, FCat.StatCaption('headshot-damage'), ValueText(FScore.Headshot, True));
  Row(stBlue, 'Armure effective', FormatFloat('#,##0', FScore.Armor));
  Row(stYellow, FCat.StatCaption('skill-tier'), FormatFloat('0.#', FScore.SkillTier));
  if Abs(FScore.AmpFactor - 1) > 0.0001 then
    Row(stNeutral, 'Amplification', '×' + FormatFloat('0.00', FScore.AmpFactor));
  Inc(Cy, Pad - Px(4));
  Result := Cy - Start;
end;

{ Somme brute des attributs des pièces, à la manière d'un récapitulatif. }
function TBuildView.SumCard(X, Y, W: Integer): Integer;
var
  Names: TStringList;
  Vals: array of Double;
  Pcts: array of Boolean;
  Pad, Cy, Start, I, R, Idx, T: Integer;
  Tone: TStatTone;
  Lines: TStringList;

  procedure AddRoll(const Roll: TRoll);
  var
    K: Integer;
  begin
    if Roll.StatId = '' then
      Exit;
    K := Names.IndexOf(Roll.StatId);
    if K < 0 then
    begin
      K := Names.Add(Roll.StatId);
      SetLength(Vals, Names.Count);
      SetLength(Pcts, Names.Count);
      Vals[K] := 0;
      Pcts[K] := Roll.IsPercent;
    end;
    Vals[K] := Vals[K] + Roll.Value;
  end;

begin
  Pad := Px(14);
  Start := Y;
  if FDraw then
  begin
    FDraw := False;
    Result := SumCard(X, Y, W);
    FDraw := True;
    Box(Rect(X, Y, X + W, Y + Result), FPal.Card, FPal.Border);
  end;
  Names := TStringList.Create;
  try
    for I := 0 to 5 do
      if FLoadout.Filled[I] then
        for R := 0 to High(FLoadout.Slots[I].Rolls) do
          AddRoll(FLoadout.Slots[I].Rolls[R]);
    Cy := Y + Pad;
    UseFont(8, True, FPal.Muted);
    Txt(X + Pad, Cy, 'SOMME DES ATTRIBUTS');
    Inc(Cy, TextH + Px(8));
    for T := Ord(stRed) to Ord(stNeutral) do
      for Idx := 0 to Names.Count - 1 do
      begin
        Tone := StatTone(Names[Idx]);
        if Ord(Tone) <> T then
          Continue;
        Inc(Cy, StatRow(X + Pad, Cy, W - 2 * Pad, Tone, '', FCat.StatCaption(Names[Idx]),
          ValueText(Vals[Idx], Pcts[Idx]), '') + Px(4));
      end;
    if Names.Count = 0 then
    begin
      UseFont(9, False, FPal.Muted);
      Txt(X + Pad, Cy, 'Aucun attribut.');
      Inc(Cy, TextH);
    end;
    Inc(Cy, Px(6));
    UseFont(8, False, FPal.Muted);
    Lines := Wrap('Attributs et mods des six pièces additionnés. Talents, bonus, '
      + 'montre et spécialisation sont comptés dans le score, pas ici.', W - 2 * Pad, 0);
    try
      for I := 0 to Lines.Count - 1 do
      begin
        Txt(X + Pad, Cy, Lines[I]);
        Inc(Cy, TextH);
      end;
    finally
      Lines.Free;
    end;
    Inc(Cy, Pad);
  finally
    Names.Free;
  end;
  Result := Cy - Start;
end;

function TBuildView.BonusCard(X, Y, W: Integer): Integer;
var
  Pad, Cy, Start, I, P, Count, Most: Integer;
  Groups: TStringList;
  IsSet: Boolean;
  Id, Title, Line: string;
  Bag: TBonusBag;
  B: TBonus;
  Info: TGearSetInfo;
  Brand: TBrand;
  IsOn: Boolean;
  Col: TColor;
begin
  Pad := Px(14);
  Start := Y;
  if FDraw then
  begin
    FDraw := False;
    Result := BonusCard(X, Y, W);
    FDraw := True;
    Box(Rect(X, Y, X + W, Y + Result), FPal.Card, FPal.Border);
  end;
  Groups := TStringList.Create;
  try
    for I := 0 to 5 do
      if FLoadout.Filled[I] then
      begin
        if FLoadout.Slots[I].SetId <> '' then
          Id := 'S:' + FLoadout.Slots[I].SetId
        else if FLoadout.Slots[I].BrandId <> '' then
          Id := 'B:' + FLoadout.Slots[I].BrandId
        else
          Continue;
        if Groups.IndexOf(Id) < 0 then
          Groups.Add(Id);
      end;
    Cy := Y + Pad;
    UseFont(8, True, FPal.Muted);
    Txt(X + Pad, Cy, 'BONUS DE MARQUES ET D''ENSEMBLES');
    Inc(Cy, TextH + Px(8));
    for I := 0 to Groups.Count - 1 do
    begin
      IsSet := Groups[I][1] = 'S';
      Id := Copy(Groups[I], 3, MaxInt);
      Count := 0;
      for P := 0 to 5 do
        if FLoadout.Filled[P] then
          if (IsSet and (FLoadout.Slots[P].SetId = Id)) or
             ((not IsSet) and (FLoadout.Slots[P].SetId = '') and (FLoadout.Slots[P].BrandId = Id)) then
            Inc(Count);
      if IsSet then
      begin
        Info := FCat.SetById(Id);
        Title := FCat.Localized(Info.Name, Info.NameFr);
        Bag := FCat.BonusesOf('gearset', Id);
        Most := SET_TALENT_PIECES;
      end
      else
      begin
        Brand := FCat.BrandById(Id);
        Title := FCat.Localized(Brand.Name, Brand.NameFr);
        Bag := FCat.BonusesOf('brand', Id);
        Most := 0;
      end;
      if Bag <> nil then
        for P := 0 to High(Bag.Items) do
          Most := Max(Most, Bag.Items[P].Pieces);
      if Most = 0 then
        Most := 3;
      if Title = '' then
        Title := Id;
      UseFont(9, True, FPal.Text);
      Txt(X + Pad, Cy, Ellipsis(UTF8UpperCase(Title), W - 2 * Pad - Px(40)));
      if Count >= Most then
        UseFont(9, True, RGBToColor(46, 180, 110))
      else
        UseFont(9, True, FPal.Muted);
      TxtRight(X + W - Pad, Cy, Format('%d/%d', [Min(Count, Most), Most]));
      UseFont(9, True, FPal.Text);
      Inc(Cy, TextH + Px(4));
      if Bag <> nil then
        for P := 0 to High(Bag.Items) do
        begin
          B := Bag.Items[P];
          IsOn := Count >= B.Pieces;
          if B.StatId <> '' then
            Line := '+' + ValueText(B.Amount, B.IsPercent) + ' ' + FCat.StatCaption(B.StatId)
          else if B.TalentName <> '' then
            Line := FCat.TalentCaption(B.TalentName)
          else
            Continue;
          if IsOn then
            Col := FPal.Text
          else
            Col := FPal.Muted;
          UseFont(8, True, FPal.Muted);
          Txt(X + Pad, Cy, IntToStr(B.Pieces) + ' pc');
          UseFont(8, IsOn, Col);
          Txt(X + Pad + Px(36), Cy, Ellipsis(Line, W - 2 * Pad - Px(36)));
          Inc(Cy, TextH + Px(2));
        end;
      if IsSet and (Info.Talent4 <> '') then
      begin
        IsOn := Count >= SET_TALENT_PIECES;
        if IsOn then
          Col := FPal.Accent
        else
          Col := FPal.Muted;
        UseFont(8, True, FPal.Muted);
        Txt(X + Pad, Cy, IntToStr(SET_TALENT_PIECES) + ' pc');
        UseFont(8, True, Col);
        Txt(X + Pad + Px(36), Cy, Ellipsis(FCat.TalentCaption(Info.Talent4), W - 2 * Pad - Px(36)));
        Inc(Cy, TextH + Px(2));
      end;
      Inc(Cy, Px(10));
    end;
    if Groups.Count = 0 then
    begin
      UseFont(9, False, FPal.Muted);
      Txt(X + Pad, Cy, 'Aucune marque ni ensemble.');
      Inc(Cy, TextH + Px(10));
    end;
    Inc(Cy, Pad - Px(10));
  finally
    Groups.Free;
  end;
  Result := Cy - Start;
end;

function TBuildView.TalentCard(X, Y, W: Integer): Integer;
var
  Pad, Cy, Start, I, N: Integer;
  Lines: TStringList;

  procedure One(const SlotId: string; const It: TItem);
  var
    K: Integer;
    Head, Held, Other: string;
  begin
    if It.Talent = '' then
      Exit;
    Inc(N);
    UseFont(7, True, FPal.Muted);
    Head := UTF8UpperCase(FrSlot(SlotId));
    Txt(X + Pad, Cy + Px(2), Head);
    UseFont(9, True, FPal.Accent);
    Txt(X + Pad + Px(110), Cy, Ellipsis(FCat.TalentCaption(It.Talent), W - 2 * Pad - Px(110)));
    Inc(Cy, TextH);
    UseFont(8, False, FPal.Muted);
    Txt(X + Pad + Px(110), Cy, Ellipsis(FCat.Localized(It.Name, It.NameFr), W - 2 * Pad - Px(110)));
    Inc(Cy, TextH + Px(2));
    Lines := Wrap(TalentText(It.Talent), W - 2 * Pad, 3);
    try
      for K := 0 to Lines.Count - 1 do
      begin
        Txt(X + Pad, Cy, Lines[K]);
        Inc(Cy, TextH);
      end;
    finally
      Lines.Free;
    end;
    WeaponClasses(SlotId, Held, Other);
    Inc(Cy, SynergyLines(X + Pad, Cy, W - 2 * Pad, It.Talent, Held, Other));
    Inc(Cy, Px(10));
  end;

begin
  Pad := Px(14);
  Start := Y;
  if FDraw then
  begin
    FDraw := False;
    Result := TalentCard(X, Y, W);
    FDraw := True;
    Box(Rect(X, Y, X + W, Y + Result), FPal.Card, FPal.Border);
  end;
  N := 0;
  Cy := Y + Pad;
  UseFont(8, True, FPal.Muted);
  Txt(X + Pad, Cy, 'TALENTS');
  Inc(Cy, TextH + Px(8));
  for I := 0 to 5 do
    if FLoadout.Filled[I] then
      One(GEAR_SLOT_IDS[I], FLoadout.Slots[I]);
  if FLoadout.HasPrimary then
    One('primary', FLoadout.Primary);
  if FLoadout.HasSecondary then
    One('secondary', FLoadout.Secondary);
  if FLoadout.HasSidearm then
    One('sidearm', FLoadout.Sidearm);
  if N = 0 then
  begin
    UseFont(9, False, FPal.Muted);
    Txt(X + Pad, Cy, 'Aucun talent.');
    Inc(Cy, TextH + Px(10));
  end;
  Inc(Cy, Pad - Px(10));
  Result := Cy - Start;
end;

{ ---------- mise en page ---------- }

function TBuildView.Layout(AWidth: Integer; Draw: Boolean): Integer;
const
  WIds: array[0..2] of string = ('primary', 'secondary', 'sidearm');
var
  M, Gap, MainW, SideX, SideW, Cols, CardW, X, Y, I, J, RowTop, RowH, Col, SideY: Integer;
  Wide: Boolean;
  Heights: array[0..5] of Integer;
  WH: array[0..2] of Integer;
  Weap: array[0..2] of TItem;
  WHas: array[0..2] of Boolean;
  Sub, Spec: string;
  Lines: TStringList;
begin
  FDraw := Draw;
  if not Draw then
    FCanvas := FMeasure.Canvas
  else if FTarget <> nil then
    FCanvas := FTarget
  else
    FCanvas := Canvas;
  M := Px(16);
  Gap := Px(12);
  if Draw then
  begin
    FCanvas.Brush.Style := bsSolid;
    FCanvas.Brush.Color := FPal.Bg;
    if FTarget <> nil then
      FCanvas.FillRect(0, 0, AWidth, FTargetH)
    else
      FCanvas.FillRect(0, 0, Width, Height);
  end;
  if not FHasBuild or (FCat = nil) then
  begin
    Y := M + Px(20);
    UseFont(12, True, FPal.Text);
    for I := 0 to FEmptyText.Count - 1 do
    begin
      if I = 1 then
        UseFont(9, False, FPal.Muted);
      Lines := Wrap(FEmptyText[I], Max(Px(100), AWidth - 2 * M), 0);
      try
        for J := 0 to Lines.Count - 1 do
        begin
          Txt(M, Y, Lines[J]);
          Inc(Y, TextH + Px(2));
        end;
      finally
        Lines.Free;
      end;
      Inc(Y, Px(4));
    end;
    Exit(Y + M);
  end;

  { Colonne des totaux à droite dès que deux cartes tiennent à côté. }
  Wide := AWidth - 2 * M - Px(SIDE_W) - Px(20) >= 2 * Px(CARD_MIN_W) + Gap;
  if Wide then
  begin
    SideW := Px(SIDE_W);
    MainW := AWidth - 2 * M - SideW - Px(20);
    SideX := M + MainW + Px(20);
  end
  else
  begin
    MainW := AWidth - 2 * M;
    SideW := MainW;
    SideX := M;
  end;
  if MainW >= 3 * Px(CARD_MIN_W) + 2 * Gap then
    Cols := 3
  else if MainW >= 2 * Px(CARD_MIN_W) + Gap then
    Cols := 2
  else
    Cols := 1;
  CardW := (MainW - (Cols - 1) * Gap) div Cols;

  { en-tête }
  Y := M;
  UseFont(8, True, FPal.Accent);
  Txt(M, Y, 'BUILD GÉNÉRÉ');
  Inc(Y, TextH + Px(2));
  UseFont(20, True, FPal.Text);
  Txt(M, Y, Ellipsis(FTitle, AWidth - 2 * M));
  Inc(Y, TextH + Px(2));
  Spec := '';
  for I := 0 to High(FCat.Specs) do
    if SameText(FCat.Specs[I].Id, FReq.Specialization) then
      Spec := FCat.Specs[I].Name;
  Sub := '';
  if Spec <> '' then
    Sub := 'Spécialisation : ' + Spec;
  if FLoadout.Skill1 <> '' then
  begin
    if Sub <> '' then
      Sub := Sub + '   ·   ';
    Sub := Sub + 'Compétences : ' + FLoadout.Skill1;
    if FLoadout.Skill2 <> '' then
      Sub := Sub + ', ' + FLoadout.Skill2;
  end;
  if FReq.UseWatch then
  begin
    if Sub <> '' then
      Sub := Sub + '   ·   ';
    Sub := Sub + 'Montre SHD';
  end;
  if Sub <> '' then
  begin
    UseFont(9, False, FPal.Muted);
    Txt(M, Y, Ellipsis(Sub, AWidth - 2 * M));
    Inc(Y, TextH);
  end;
  if FNote <> '' then
  begin
    UseFont(8, False, FPal.Muted);
    Lines := Wrap(FNote, AWidth - 2 * M, 3);
    try
      for I := 0 to Lines.Count - 1 do
      begin
        Txt(M, Y, Lines[I]);
        Inc(Y, TextH);
      end;
    finally
      Lines.Free;
    end;
  end;
  Inc(Y, Px(16));
  SideY := Y;

  { équipement }
  Inc(Y, SectionTitle(M, Y, 'Équipement'));
  FDraw := False;
  for I := 0 to 5 do
    Heights[I] := ItemCard(0, 0, CardW, 0, GEAR_SLOT_IDS[I], FLoadout.Slots[I], FLoadout.Filled[I]);
  FDraw := Draw;
  I := 0;
  while I < 6 do
  begin
    RowTop := Y;
    RowH := 0;
    for Col := 0 to Cols - 1 do
      if I + Col < 6 then
        RowH := Max(RowH, Heights[I + Col]);
    for Col := 0 to Cols - 1 do
      if I + Col < 6 then
      begin
        X := M + Col * (CardW + Gap);
        ItemCard(X, RowTop, CardW, RowH, GEAR_SLOT_IDS[I + Col], FLoadout.Slots[I + Col], FLoadout.Filled[I + Col]);
      end;
    Inc(Y, RowH + Gap);
    Inc(I, Cols);
  end;

  { armes }
  Weap[0] := FLoadout.Primary;
  Weap[1] := FLoadout.Secondary;
  Weap[2] := FLoadout.Sidearm;
  WHas[0] := FLoadout.HasPrimary;
  WHas[1] := FLoadout.HasSecondary;
  WHas[2] := FLoadout.HasSidearm;
  if WHas[0] or WHas[1] or WHas[2] then
  begin
    Inc(Y, Px(8));
    Inc(Y, SectionTitle(M, Y, 'Armes'));
    FDraw := False;
    for I := 0 to 2 do
      WH[I] := ItemCard(0, 0, CardW, 0, WIds[I], Weap[I], WHas[I]);
    FDraw := Draw;
    I := 0;
    while I < 3 do
    begin
      RowH := 0;
      for Col := 0 to Cols - 1 do
        if I + Col < 3 then
          RowH := Max(RowH, WH[I + Col]);
      for Col := 0 to Cols - 1 do
        if I + Col < 3 then
          ItemCard(M + Col * (CardW + Gap), Y, CardW, RowH, WIds[I + Col], Weap[I + Col], WHas[I + Col]);
      Inc(Y, RowH + Gap);
      Inc(I, Cols);
    end;
  end;

  { totaux }
  if not Wide then
  begin
    Inc(Y, Px(8));
    SideY := Y;
  end;
  Inc(SideY, SectionTitle(SideX, SideY, 'Totaux'));
  Inc(SideY, ScoreCard(SideX, SideY, SideW) + Gap);
  Inc(SideY, KeyStatsCard(SideX, SideY, SideW) + Gap);
  Inc(SideY, BonusCard(SideX, SideY, SideW) + Gap);
  Inc(SideY, SumCard(SideX, SideY, SideW) + Gap);
  if not Wide then
  begin
    Inc(SideY, TalentCard(SideX, SideY, SideW) + Gap);
    Y := SideY;
  end
  else
  begin
    Inc(SideY, TalentCard(SideX, SideY, SideW) + Gap);
    Y := Max(Y, SideY);
  end;
  Result := Y + M;
end;

procedure TBuildView.Paint;
begin
  Layout(ClientWidth, True);
  FCanvas := FMeasure.Canvas;
end;

procedure TBuildView.UpdateHeight;
var
  H: Integer;
begin
  if FSizing then
    Exit;
  FSizing := True;
  try
    FMeasure.Canvas.Font.PixelsPerInch := Font.PixelsPerInch;
    H := Layout(ClientWidth, False);
    FLastWidth := ClientWidth;
    if H <> Height then
      Height := H;
  finally
    FSizing := False;
  end;
  Invalidate;
end;

procedure TBuildView.Resize;
begin
  inherited Resize;
  if (ClientWidth <> FLastWidth) and not FSizing then
    UpdateHeight;
end;

function TBuildView.ContentHeight(AWidth: Integer): Integer;
begin
  Result := Layout(AWidth, False);
  FCanvas := FMeasure.Canvas;
end;

procedure TBuildView.RenderTo(ACanvas: TCanvas; AWidth, AHeight: Integer);
begin
  FTarget := ACanvas;
  FTargetH := AHeight;
  try
    Layout(AWidth, True);
  finally
    FTarget := nil;
    FCanvas := FMeasure.Canvas;
  end;
end;

function TBuildView.SaveToPng(const FileName: string; AWidth: Integer): Boolean;
var
  Png: TPortableNetworkGraphic;
  H: Integer;
begin
  Result := False;
  H := ContentHeight(AWidth);
  Png := TPortableNetworkGraphic.Create;
  try
    Png.SetSize(AWidth, H);
    RenderTo(Png.Canvas, AWidth, H);
    Png.SaveToFile(FileName);
    Result := True;
  finally
    Png.Free;
  end;
end;

procedure TBuildView.ShowBuild(Cat: TCatalog; const L: TLoadout; const Sc: TScore;
  const Req: TBuildRequest; const Title, Note: string);
begin
  FCat := Cat;
  FLoadout := L;
  FScore := Sc;
  FReq := Req;
  FTitle := Title;
  FNote := Note;
  FHasBuild := True;
  UpdateHeight;
end;

procedure TBuildView.ShowEmpty(const Lines: string);
begin
  FHasBuild := False;
  FEmptyText.Text := Lines;
  UpdateHeight;
end;

end.
