unit RadIA.Core.EditorTextChange;

interface

type
  TRadIAEditorTextChange = record
  private
    FStartByte: Integer;
    FEndByte: Integer;
    FReplacement: UTF8String;
  public
    constructor Create(const ACurrent, AProposed: string);
    property StartByte: Integer read FStartByte;
    property EndByte: Integer read FEndByte;
    property Replacement: UTF8String read FReplacement;
  end;

implementation

uses
  System.Math,
  System.SysUtils;

function IsContinuation(const AValue: AnsiChar): Boolean;
begin
  Result := (Byte(AValue) and $C0) = $80;
end;

constructor TRadIAEditorTextChange.Create(const ACurrent, AProposed: string);
var
  LCurrent, LProposed: UTF8String;
  LPrefix, LSuffix, LMaximum: Integer;
begin
  LCurrent := UTF8Encode(ACurrent);
  LProposed := UTF8Encode(AProposed);
  LMaximum := Min(Length(LCurrent), Length(LProposed));
  LPrefix := 0;
  while (LPrefix < LMaximum) and (LCurrent[LPrefix + 1] = LProposed[LPrefix + 1]) do
    Inc(LPrefix);
  while (LPrefix > 0) and (LPrefix < Length(LProposed)) and IsContinuation(LProposed[LPrefix + 1]) do
    Dec(LPrefix);
  LSuffix := 0;
  while (LSuffix < LMaximum - LPrefix) and
    (LCurrent[Length(LCurrent) - LSuffix] = LProposed[Length(LProposed) - LSuffix]) do
    Inc(LSuffix);
  while (LSuffix > 0) and IsContinuation(LProposed[Length(LProposed) - LSuffix + 1]) do
    Dec(LSuffix);
  FStartByte := LPrefix;
  FEndByte := Length(LCurrent) - LSuffix;
  FReplacement := Copy(LProposed, LPrefix + 1, Length(LProposed) - LPrefix - LSuffix);
end;

end.
