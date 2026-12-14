program test_buildengine;

{$mode objfpc}{$H+}

uses
  Classes, consoletestrunner, uEngineTests;

var
  App: TTestRunner;
begin
  App := TTestRunner.Create(nil);
  App.Initialize;
  App.Title := 'Moteur de builds Division 2';
  App.Run;
  App.Free;
end.
