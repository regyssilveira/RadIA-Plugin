unit RadIA.Core.FireDAC.ParameterValues;

interface

uses
  RadIA.Core.Patches;

type
  TRadIAFireDACParameterValueFix = class sealed
  public
    class function AdjustSpec(const APatches: IRadIAPatchService; const ASpec: TRadIAPatchSpec;
      const AFromAccessor, AToAccessor: string; out AAdjustedSpec: TRadIAPatchSpec): TRadIAPatchResult; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  RadIA.Core.Workspace,
  RadIA.Semantic.Lexer;

type
  TRadIAFireDACAssignedValue = record
    OriginalText: string;
    Separator: string;
    Value: string;
  end;

function AccessorsAreAssignmentCompatible(const AFrom, ATo: string): Boolean;
begin
  Result := SameText(ATo, 'Value') or
    (SameText(AFrom, 'AsInteger') and SameText(ATo, 'AsLargeInt')) or
    ((IndexText(AFrom, ['AsInteger', 'AsLargeInt', 'AsFloat', 'AsCurrency', 'AsDateTime']) >= 0) and
      (IndexText(ATo, ['AsFloat', 'AsCurrency', 'AsDateTime']) >= 0));
end;

function IsLiteralValue(const ATokens: TList<TRadIASemanticToken>): Boolean;
begin
  Result := False;
  if ATokens.Count = 4 then
    Result := (ATokens[2].Kind in [stkString, stkNumber]) or
      SameText(ATokens[2].Text, 'True') or SameText(ATokens[2].Text, 'False')
  else if ATokens.Count = 5 then
    Result := ((ATokens[2].Text = '-') or (ATokens[2].Text = '+')) and
      (ATokens[3].Kind = stkNumber);
end;

function ReadAssignmentTokens(const ASource: string; const AStart, AAccessorEnd: Integer;
  const ATokens: TList<TRadIASemanticToken>): Boolean;
var
  LFoundAccessor: Boolean;
  LToken: TRadIASemanticToken;
begin
  LFoundAccessor := False;
  for LToken in TRadIASemanticLexer.Tokenize(ASource) do
  begin
    if LToken.StartOffset = AStart then
      LFoundAccessor := LToken.Kind = stkIdentifier;
    if (LToken.StartOffset < AAccessorEnd) or (LToken.Kind in [stkWhitespace, stkComment]) then
      Continue;
    ATokens.Add(LToken);
    if (LToken.Text = ';') or (ATokens.Count > 5) then
      Break;
  end;
  Result := LFoundAccessor and (ATokens.Count >= 4) and
    (ATokens[0].Text = ':') and (ATokens[1].Text = '=') and
    (ATokens.Last.Text = ';') and IsLiteralValue(ATokens);
end;

function ReadAssignedValue(const ASource, AAccessor: string; out AValue: TRadIAFireDACAssignedValue): Boolean;
var
  LAccessorEnd: Integer;
  LEnd: Integer;
  LStart: Integer;
  LTokens: TList<TRadIASemanticToken>;
begin
  Result := False;
  AValue := Default(TRadIAFireDACAssignedValue);
  LStart := Pos(AAccessor, ASource);
  if (LStart = 0) or (PosEx(AAccessor, ASource, LStart + 1) > 0) then
    Exit;
  LAccessorEnd := LStart - 1 + Length(AAccessor);
  LTokens := TList<TRadIASemanticToken>.Create;
  try
    if not ReadAssignmentTokens(ASource, LStart - 1, LAccessorEnd, LTokens) then
      Exit;
    LEnd := LTokens[LTokens.Count - 2].StartOffset + LTokens[LTokens.Count - 2].Length;
    AValue.OriginalText := Copy(ASource, LStart, LEnd - LStart + 1);
    AValue.Separator := Copy(ASource, LAccessorEnd + 1, LTokens[2].StartOffset - LAccessorEnd);
    AValue.Value := Copy(ASource, LTokens[2].StartOffset + 1, LEnd - LTokens[2].StartOffset);
    Result := True;
  finally
    LTokens.Free;
  end;
end;

function TryNumericLiteral(const AValue, AAccessor: string; out AResult: string): Boolean;
var
  LCurrency: Currency;
  LFloat: Double;
  LInteger: Int64;
begin
  AResult := AValue;
  if IndexText(AAccessor, ['AsInteger', 'AsLargeInt']) >= 0 then
  begin
    Result := TryStrToInt64(AValue, LInteger);
    if Result and SameText(AAccessor, 'AsInteger') then
      Result := (LInteger >= Low(Integer)) and (LInteger <= High(Integer));
    if Result then
      AResult := IntToStr(LInteger);
    Exit;
  end;
  if SameText(AAccessor, 'AsCurrency') then
    Exit(TRegEx.IsMatch(AValue, '^[+-]?[0-9]+(?:\.[0-9]{1,4})?$') and
      TryStrToCurr(AValue, LCurrency, TFormatSettings.Invariant));
  Result := SameText(AAccessor, 'AsFloat') and
    TRegEx.IsMatch(AValue, '^[+-]?[0-9]+(?:\.[0-9]+)?(?:[Ee][+-]?[0-9]+)?$') and
    TryStrToFloat(AValue, LFloat, TFormatSettings.Invariant);
end;

function ConvertLiteral(const AValue, AAccessor: string; out AResult: string): Boolean;
var
  LQuoted: Boolean;
  LValue: string;
begin
  LValue := AValue.Trim;
  LQuoted := (Length(LValue) >= 2) and (LValue[Low(LValue)] = #39) and (LValue[High(LValue)] = #39);
  if LQuoted then
    LValue := StringReplace(Copy(LValue, 2, Length(LValue) - 2), #39 + #39, #39, [rfReplaceAll]).Trim;
  if SameText(AAccessor, 'AsString') then
  begin
    AResult := AValue;
    if not LQuoted then
      AResult := QuotedStr(LValue);
    Exit(True);
  end;
  if SameText(AAccessor, 'AsBoolean') then
  begin
    AResult := 'False';
    if SameText(LValue, 'True') or (LValue = '1') then
      AResult := 'True'
    else if not SameText(LValue, 'False') and (LValue <> '0') then
      Exit(False);
    Exit(True);
  end;
  Result := TryNumericLiteral(LValue, AAccessor, AResult);
end;

class function TRadIAFireDACParameterValueFix.AdjustSpec(const APatches: IRadIAPatchService;
  const ASpec: TRadIAPatchSpec; const AFromAccessor, AToAccessor: string;
  out AAdjustedSpec: TRadIAPatchSpec): TRadIAPatchResult;
var
  LAssigned: TRadIAFireDACAssignedValue;
  LReader: IRadIAPatchSourceReader;
  LReplacement: string;
  LSnapshot: TRadIAEditorContent;
begin
  AAdjustedSpec := ASpec;
  if AccessorsAreAssignmentCompatible(AFromAccessor, AToAccessor) then
    Exit(TRadIAPatchResult.Succeeded(Default(TRadIAPatchPreview)));
  if not Supports(APatches, IRadIAPatchSourceReader, LReader) or
    not LReader.TryReadSource(ASpec.TargetFile, LSnapshot) then
    Exit(TRadIAPatchResult.Failed('source_snapshot_unavailable',
      'A complete task buffer is required to prepare a value-safe FireDAC accessor change.'));
  if not SameText(LSnapshot.Revision, ASpec.BaseRevision) then
    Exit(TRadIAPatchResult.Failed('precondition_failed', 'The FireDAC task buffer changed before preparation.'));
  if not ReadAssignedValue(LSnapshot.Content, ASpec.OriginalText, LAssigned) or
    not ConvertLiteral(LAssigned.Value, AToAccessor, LReplacement) then
    Exit(TRadIAPatchResult.Failed('value_conversion_requires_review',
      'The assigned value requires an explicit reviewed conversion; the accessor alone cannot be changed safely.'));
  AAdjustedSpec := TRadIAPatchSpec.Create(ASpec.TargetFile, ASpec.BaseRevision, LAssigned.OriginalText,
    ASpec.ReplacementText + LAssigned.Separator + LReplacement);
  Result := TRadIAPatchResult.Succeeded(Default(TRadIAPatchPreview));
end;

end.
