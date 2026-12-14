unit RadIA.Tests.EditorTextChange;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTestRadIAEditorTextChange = class
  public
    [Test]
    [TestCase('NoFinalBreak', '0')]
    [TestCase('LF', '1')]
    [TestCase('CRLF', '2')]
    [TestCase('Accent', '3')]
    [TestCase('Supplementary', '4')]
    [TestCase('Delete', '5')]
    [TestCase('Insert', '6')]
    [TestCase('Empty', '7')]
    [TestCase('Equal', '8')]
    procedure PreservesUnchangedBytesAndUnicodeBoundaries(const ACase: Integer);
  end;

implementation

uses
  System.SysUtils,
  RadIA.Core.EditorTextChange;

procedure TTestRadIAEditorTextChange.PreservesUnchangedBytesAndUnicodeBoundaries(const ACase: Integer);
var
  LCurrent, LProposed: string;
  LCurrentBytes, LExpectedBytes, LActual: UTF8String;
  LChange: TRadIAEditorTextChange;
begin
  LCurrent := 'begin'#10'  Result := 0;'#10'end.';
  LProposed := 'begin'#10'  Result := 55;'#10'end.';
  case ACase of
    1: begin LCurrent := LCurrent + #10; LProposed := LProposed + #10; end;
    2: begin
      LCurrent := StringReplace(LCurrent + #10, #10, #13#10, [rfReplaceAll]);
      LProposed := StringReplace(LProposed + #10, #10, #13#10, [rfReplaceAll]);
    end;
    3: begin LCurrent := 'caf'#$00E9' tail'; LProposed := 'caf'#$00EA' tail'; end;
    4: begin LCurrent := 'x'#$D83D#$DE00' tail'; LProposed := 'x'#$D83D#$DE01' tail'; end;
    5: begin LCurrent := 'remove'; LProposed := ''; end;
    6: begin LCurrent := ''; LProposed := 'insert'; end;
    7: begin LCurrent := ''; LProposed := ''; end;
    8: LProposed := LCurrent;
  end;
  LCurrentBytes := UTF8Encode(LCurrent);
  LExpectedBytes := UTF8Encode(LProposed);
  LChange := TRadIAEditorTextChange.Create(LCurrent, LProposed);
  LActual := Copy(LCurrentBytes, 1, LChange.StartByte) + LChange.Replacement +
    Copy(LCurrentBytes, LChange.EndByte + 1, MaxInt);
  Assert.IsTrue(LExpectedBytes = LActual, 'The edit must reconstruct the exact UTF-8 bytes.');
  if LChange.StartByte < Length(LCurrentBytes) then
    Assert.IsTrue((Byte(LCurrentBytes[LChange.StartByte + 1]) and $C0) <> $80,
      'The replacement must start at a UTF-8 character boundary.');
  if LChange.EndByte < Length(LCurrentBytes) then
    Assert.IsTrue((Byte(LCurrentBytes[LChange.EndByte + 1]) and $C0) <> $80,
      'The preserved suffix must start at a UTF-8 character boundary.');
end;

initialization
  TDUnitX.RegisterTestFixture(TTestRadIAEditorTextChange);

end.
