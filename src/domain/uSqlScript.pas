unit uSqlScript;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

function SplitSqlScript(const Source: string): TStringList;

implementation

function SplitSqlScript(const Source: string): TStringList;
var
  I, Start: Integer;
  InString, InLine, InBlock: Boolean;
  Ch: Char;
  Stmt: string;

  procedure Emit;
  begin
    Stmt := Trim(Copy(Source, Start, I - Start));
    if Stmt <> '' then
      Result.Add(Stmt);
    Start := I + 1;
  end;

begin
  Result := TStringList.Create;
  InString := False;
  InLine := False;
  InBlock := False;
  Start := 1;
  I := 1;
  while I <= Length(Source) do
  begin
    Ch := Source[I];
    if InLine then
    begin
      if (Ch = #10) or (Ch = #13) then
      begin
        InLine := False;
        if (Start = I) or (Trim(Copy(Source, Start, I - Start)) = '') then
          Start := I + 1;
      end;
    end
    else if InBlock then
    begin
      if (Ch = '*') and (I < Length(Source)) and (Source[I + 1] = '/') then
      begin
        InBlock := False;
        Inc(I);
        Start := I + 1;
      end;
    end
    else if InString then
    begin
      if Ch = '''' then
      begin
        if (I < Length(Source)) and (Source[I + 1] = '''') then
          Inc(I)
        else
          InString := False;
      end;
    end
    else if (Ch = '-') and (I < Length(Source)) and (Source[I + 1] = '-') then
    begin
      InLine := True;
      Inc(I);
    end
    else if (Ch = '/') and (I < Length(Source)) and (Source[I + 1] = '*') then
    begin
      InBlock := True;
      Inc(I);
    end
    else if Ch = '''' then
      InString := True
    else if Ch = ';' then
      Emit;
    Inc(I);
  end;
  if Start <= Length(Source) then
  begin
    I := Length(Source) + 1;
    Emit;
  end;
end;

end.
