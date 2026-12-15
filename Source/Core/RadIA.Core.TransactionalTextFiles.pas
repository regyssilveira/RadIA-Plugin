unit RadIA.Core.TransactionalTextFiles;

interface

type
  TRadIATransactionalTextFile = class sealed
  public
    class function Apply(
      const AFileName: string;
      const AExpectedRevision: string;
      const ANewContent: string;
      out AAppliedRevision: string
    ): Boolean; static;
    class function Read(
      const AFileName: string;
      out AContent: string
    ): Boolean; static;
  end;

implementation

uses
  System.Hash,
  System.IOUtils,
  System.SysUtils,
  Winapi.Windows;

type
  TRadIATextFileFormat = record
    // TEncoding returns shared instances; this record borrows them.
    Encoding: TEncoding;
    PreambleLength: Integer;
  end;

function SameBytes(const ALeft, ARight: TBytes): Boolean;
begin
  Result := Length(ALeft) = Length(ARight);
  if Result and (Length(ALeft) > 0) then
    Result := CompareMem(@ALeft[0], @ARight[0], Length(ALeft));
end;

function TryDecodeLosslessly(const ABytes: TBytes; const AEncoding: TEncoding;
  out AContent: string): Boolean;
begin
  AContent := '';
  try
    AContent := AEncoding.GetString(ABytes);
    Result := SameBytes(ABytes, AEncoding.GetBytes(AContent));
  except
    on E: EEncodingError do
      Result := False;
  end;
  if not Result then
    AContent := '';
end;

function IsBinaryForm(const AFileName: string; const ABytes: TBytes): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.dfm') and
    (Length(ABytes) >= 4) and (ABytes[0] = Ord('T')) and
    (ABytes[1] = Ord('P')) and (ABytes[2] = Ord('F')) and
    (ABytes[3] = Ord('0'));
end;

function DecodeText(
  const AFileName: string;
  out AContent: string;
  out AFormat: TRadIATextFileFormat
): Boolean;
var
  LBytes: TBytes;
  LTextBytes: TBytes;
begin
  Result := False;
  AContent := '';
  AFormat := Default(TRadIATextFileFormat);
  if not TFile.Exists(AFileName) then
    Exit;
  LBytes := TFile.ReadAllBytes(AFileName);
  if IsBinaryForm(AFileName, LBytes) then
    Exit;
  AFormat.PreambleLength := TEncoding.GetBufferEncoding(LBytes, AFormat.Encoding, TEncoding.UTF8);
  LTextBytes := Copy(LBytes, AFormat.PreambleLength, Length(LBytes) - AFormat.PreambleLength);
  Result := TryDecodeLosslessly(LTextBytes, AFormat.Encoding, AContent);
  if not Result and (AFormat.PreambleLength = 0) then
  begin
    AFormat.Encoding := TEncoding.Default;
    Result := TryDecodeLosslessly(LTextBytes, AFormat.Encoding, AContent);
  end;
end;

function EncodeText(
  const AContent: string;
  const AFormat: TRadIATextFileFormat;
  out ABytes: TBytes
): Boolean;
var
  LContentBytes: TBytes;
begin
  Result := False;
  ABytes := nil;
  try
    LContentBytes := AFormat.Encoding.GetBytes(AContent);
    if AFormat.Encoding.GetString(LContentBytes) <> AContent then
      Exit;
    if AFormat.PreambleLength > 0 then
      ABytes := AFormat.Encoding.GetPreamble + LContentBytes
    else
      ABytes := LContentBytes;
    Result := True;
  except
    on E: EEncodingError do
      Result := False;
  end;
end;

class function TRadIATransactionalTextFile.Apply(
  const AFileName: string;
  const AExpectedRevision: string;
  const ANewContent: string;
  out AAppliedRevision: string
): Boolean;
var
  LCurrentContent: string;
  LFormat: TRadIATextFileFormat;
  LNewBytes: TBytes;
  LTemporaryFile: string;
begin
  Result := False;
  AAppliedRevision := '';
  if not DecodeText(AFileName, LCurrentContent, LFormat) then
    Exit;
  AAppliedRevision := THashSHA2.GetHashString(LCurrentContent);
  if not SameText(AAppliedRevision, AExpectedRevision) then
    Exit;
  if not EncodeText(ANewContent, LFormat, LNewBytes) then
    Exit;
  LTemporaryFile := AFileName + '.radia-' + TGUID.NewGuid.ToString + '.tmp';
  try
    TFile.WriteAllBytes(
      LTemporaryFile,
      LNewBytes
    );
    Result := MoveFileEx(
      PChar(LTemporaryFile),
      PChar(AFileName),
      MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH
    );
    if Result then
      AAppliedRevision := THashSHA2.GetHashString(ANewContent);
  finally
    if TFile.Exists(LTemporaryFile) then
      TFile.Delete(LTemporaryFile);
  end;
end;

class function TRadIATransactionalTextFile.Read(
  const AFileName: string;
  out AContent: string
): Boolean;
var
  LFormat: TRadIATextFileFormat;
begin
  Result := DecodeText(AFileName, AContent, LFormat);
end;

end.
