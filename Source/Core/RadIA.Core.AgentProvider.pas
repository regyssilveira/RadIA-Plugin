unit RadIA.Core.AgentProvider;

interface

uses
  System.SysUtils,
  RadIA.Core.AgentPricing,
  RadIA.Core.AgentRuntime,
  RadIA.Core.Interfaces;

type
  ERadIAAgentProviderTimeout = class(Exception);

  IRadIAAgentDecisionCancellation = interface
    ['{CB162130-D8A7-4F00-8365-60F829B47625}']
    procedure CancelDecision;
  end;

  TRadIAAgentProviderSettings = record
  private
    FToolCatalogJson: string;
    FTimeoutMilliseconds: Cardinal;
    FPricing: TRadIAAgentPricing;
  public
    constructor Create(
      const AToolCatalogJson: string;
      const ATimeoutMilliseconds: Cardinal
    );
    class function Default(
      const AToolCatalogJson: string
    ): TRadIAAgentProviderSettings; static;
    class function WithPricing(
      const AToolCatalogJson: string;
      const APricing: TRadIAAgentPricing
    ): TRadIAAgentProviderSettings; static;
    property ToolCatalogJson: string read FToolCatalogJson;
    property TimeoutMilliseconds: Cardinal read FTimeoutMilliseconds;
    property Pricing: TRadIAAgentPricing read FPricing;
  end;

  TRadIAAgentServiceDecisionProvider = class(
    TInterfacedObject,
    IRadIAAgentDecisionProvider,
    IRadIAAgentDecisionCancellation,
    IRadIAAgentUsageProvider
  )
  private
    FService: IRadIAService;
    FHistory: TArray<IRadIAChatMessage>;
    FSettings: TRadIAAgentProviderSettings;
    FActiveWaitState: IInterface;
    FPromptTokens: Integer;
    FCompletionTokens: Integer;
    FDecisionIndex: Integer;
    FRunId: string;
    function RequestDecision(const AContextJson: string; const ARepairFormat: Boolean): TRadIAAgentDecision;
    function BuildDecisionPrompt(
      const AContextJson: string;
      const AToolCatalogJson: string;
      const APlanApproved: Boolean;
      const AProjectCreation: Boolean
    ): string;
    function BuildRelevantToolCatalog(const AContextJson: string): string;
    class function IncludeCatalogTool(const AName, AObjective, AContextJson: string): Boolean; static;
    class function RepairPrompt(const APrompt: string; const ARepairFormat: Boolean): string; static;
    class function ContainsAny(
      const AText: string;
      const AValues: array of string
    ): Boolean; static;
    class function ExtractObjective(
      const AContextJson: string
    ): string; static;
    class function MatchesToolFamily(
      const AContext: string;
      const AName: string;
      const AContextValues: array of string;
      const ANameValues: array of string
    ): Boolean; static;
    class function IsCoreAgentTool(const AName: string): Boolean; static;
    class function IsResultRecoveryTool(const AName: string): Boolean; static;
    class function IsRelevantTool(
      const AName: string;
      const AContext: string
    ): Boolean; static;
    class function IsProjectCreationTool(const AName: string): Boolean; static;
  public
    constructor Create(
      const AService: IRadIAService;
      const AHistory: TArray<IRadIAChatMessage>;
      const ASettings: TRadIAAgentProviderSettings
    );
    function NextDecision(
      const AContextJson: string
    ): TRadIAAgentDecision;
    procedure CancelDecision;
    function GetPromptTokens: Integer;
    function GetCompletionTokens: Integer;
    function GetTotalTokens: Integer;
    function GetEstimatedCostMicros: Int64;
    function GetPricingConfigured: Boolean;
    class function ParseDecision(
      const AResponse: string
    ): TRadIAAgentDecision; static;
  end;

implementation

uses
  Winapi.Windows,
  System.Diagnostics,
  System.Hash,
  System.JSON,
  System.StrUtils,
  System.SyncObjs,
  RadIA.Core.Logger,
  RadIA.Core.TokenUsage,
  RadIA.Core.Types;

type
  IRadIAAgentProviderWaitState = interface
    ['{6239853D-E4F3-4DB3-8FF0-063831374028}']
    procedure Complete(
      const AResponse: string;
      const AError: string;
      const AUsage: TTokenUsage;
      const AFromCache: Boolean
    );
    function WaitFor(const ATimeout: Cardinal): TWaitResult;
    function GetResponse: string;
    function GetError: string;
    function GetUsage: TTokenUsage;
    function WasCached: Boolean;
  end;

  TRadIAAgentProviderWaitState = class(
    TInterfacedObject,
    IRadIAAgentProviderWaitState
  )
  private
    FEvent: TEvent;
    FResponse: string;
    FError: string;
    FCompleted: Integer;
    FUsage: TTokenUsage;
    FFromCache: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Complete(
      const AResponse: string;
      const AError: string;
      const AUsage: TTokenUsage;
      const AFromCache: Boolean
    );
    function WaitFor(const ATimeout: Cardinal): TWaitResult;
    function GetResponse: string;
    function GetError: string;
    function GetUsage: TTokenUsage;
    function WasCached: Boolean;
  end;

  TRadIAAgentDecisionMetric = record
    RunId: string;
    DecisionIndex: Integer;
    StepCount: Integer;
    ContextCharacters: Integer;
    CatalogCharacters: Integer;
    PromptCharacters: Integer;
    InstructionEnvelopeCharacters: Integer;
    FormatRepair: Boolean;
    PlanCharacters: Integer;
    EvidenceCharacters: Integer;
    RecentStepsCharacters: Integer;
    SummaryCharacters: Integer;
    HistoryCharacters: Integer;
    HistoryMessages: Integer;
    DurationMilliseconds: Int64;
    Usage: TTokenUsage;
    FromCache: Boolean;
    Outcome: string;
    DecisionKind: string;
  end;

function RadIAJsonFieldCharacters(const AObject: TJSONObject; const AName: string): Integer;
var
  LValue: TJSONValue;
begin
  LValue := AObject.GetValue(AName);
  if Assigned(LValue) then
    Result := Length(LValue.ToJSON)
  else
    Result := 0;
end;

function RadIAAgentDecisionKindName(
  const AKind: TRadIAAgentDecisionKind
): string;
begin
  case AKind of
    adPlan: Result := 'plan';
    adToolCall: Result := 'tool';
    adComplete: Result := 'complete';
    adFail: Result := 'fail';
  else
    Result := 'unknown';
  end;
end;

procedure LogRadIAAgentDecisionMetric(
  const AMetric: TRadIAAgentDecisionMetric
);
var
  LEvent: TJSONObject;
  LUsageStatus: string;
begin
  LUsageStatus := 'unknown';
  if AMetric.FromCache then
    LUsageStatus := 'cached'
  else if (AMetric.Usage.PromptTokens > 0) or
    (AMetric.Usage.CompletionTokens > 0) or
    (AMetric.Usage.TotalTokens > 0) then
    LUsageStatus := 'reported';
  LEvent := TJSONObject.Create;
  try
    LEvent.AddPair('schemaVersion', TJSONNumber.Create(1));
    LEvent.AddPair('event', 'agentDecision');
    LEvent.AddPair('runId', AMetric.RunId);
    LEvent.AddPair('decisionIndex', TJSONNumber.Create(AMetric.DecisionIndex));
    LEvent.AddPair('stepCount', TJSONNumber.Create(AMetric.StepCount));
    LEvent.AddPair('contextCharacters', TJSONNumber.Create(AMetric.ContextCharacters));
    LEvent.AddPair('catalogCharacters', TJSONNumber.Create(AMetric.CatalogCharacters));
    LEvent.AddPair('promptCharacters', TJSONNumber.Create(AMetric.PromptCharacters));
    LEvent.AddPair('instructionEnvelopeCharacters',
      TJSONNumber.Create(AMetric.InstructionEnvelopeCharacters));
    LEvent.AddPair('formatRepair', TJSONBool.Create(AMetric.FormatRepair));
    LEvent.AddPair('planCharacters', TJSONNumber.Create(AMetric.PlanCharacters));
    LEvent.AddPair('evidenceCharacters', TJSONNumber.Create(AMetric.EvidenceCharacters));
    LEvent.AddPair('recentStepsCharacters', TJSONNumber.Create(AMetric.RecentStepsCharacters));
    LEvent.AddPair('summaryCharacters', TJSONNumber.Create(AMetric.SummaryCharacters));
    LEvent.AddPair('historyCharactersSupplied', TJSONNumber.Create(AMetric.HistoryCharacters));
    LEvent.AddPair('historyMessagesSupplied', TJSONNumber.Create(AMetric.HistoryMessages));
    LEvent.AddPair('durationMilliseconds', TJSONNumber.Create(AMetric.DurationMilliseconds));
    LEvent.AddPair('promptTokens', TJSONNumber.Create(AMetric.Usage.PromptTokens));
    LEvent.AddPair('completionTokens', TJSONNumber.Create(AMetric.Usage.CompletionTokens));
    LEvent.AddPair('usageStatus', LUsageStatus);
    LEvent.AddPair('outcome', AMetric.Outcome);
    LEvent.AddPair('decisionKind', AMetric.DecisionKind);
    TLogger.Log(LEvent.ToJSON, 'AgentMetrics');
  finally
    LEvent.Free;
  end;
end;

{ TRadIAAgentProviderSettings }

constructor TRadIAAgentProviderSettings.Create(
  const AToolCatalogJson: string;
  const ATimeoutMilliseconds: Cardinal
);
begin
  if Trim(AToolCatalogJson) = '' then
    raise EArgumentException.Create(
      'Agent tool catalog must not be empty.'
    );
  if (ATimeoutMilliseconds < 1000) or
    (ATimeoutMilliseconds > 600000) then
    raise EArgumentOutOfRangeException.Create(
      'Agent decision timeout must be between 1000 and 600000 ms.'
    );
  FToolCatalogJson := AToolCatalogJson;
  FTimeoutMilliseconds := ATimeoutMilliseconds;
  FPricing := TRadIAAgentPricing.Create('', '', 0, 0);
end;

class function TRadIAAgentProviderSettings.WithPricing(
  const AToolCatalogJson: string;
  const APricing: TRadIAAgentPricing
): TRadIAAgentProviderSettings;
begin
  Result := TRadIAAgentProviderSettings.Default(AToolCatalogJson);
  if not APricing.IsConfigured then
    raise EArgumentException.Create(
      'Agent pricing must be configured before it is applied.'
    );
  Result.FPricing := APricing;
end;

class function TRadIAAgentProviderSettings.Default(
  const AToolCatalogJson: string
): TRadIAAgentProviderSettings;
begin
  Result := TRadIAAgentProviderSettings.Create(
    AToolCatalogJson,
    120000
  );
end;

{ TRadIAAgentProviderWaitState }

constructor TRadIAAgentProviderWaitState.Create;
begin
  inherited Create;
  FEvent := TEvent.Create(nil, True, False, '');
end;

destructor TRadIAAgentProviderWaitState.Destroy;
begin
  FEvent.Free;
  inherited Destroy;
end;

procedure TRadIAAgentProviderWaitState.Complete(
  const AResponse: string;
  const AError: string;
  const AUsage: TTokenUsage;
  const AFromCache: Boolean
);
begin
  if TInterlocked.CompareExchange(FCompleted, 1, 0) <> 0 then
    Exit;
  FResponse := AResponse;
  FError := AError;
  FUsage := AUsage;
  FFromCache := AFromCache;
  FEvent.SetEvent;
end;

function TRadIAAgentProviderWaitState.GetError: string;
begin
  Result := FError;
end;

function TRadIAAgentProviderWaitState.GetResponse: string;
begin
  Result := FResponse;
end;

function TRadIAAgentProviderWaitState.GetUsage: TTokenUsage;
begin
  Result := FUsage;
end;

function TRadIAAgentProviderWaitState.WasCached: Boolean;
begin
  Result := FFromCache;
end;

function TRadIAAgentProviderWaitState.WaitFor(
  const ATimeout: Cardinal
): TWaitResult;
begin
  Result := FEvent.WaitFor(ATimeout);
end;

{ TRadIAAgentServiceDecisionProvider }

constructor TRadIAAgentServiceDecisionProvider.Create(
  const AService: IRadIAService;
  const AHistory: TArray<IRadIAChatMessage>;
  const ASettings: TRadIAAgentProviderSettings
);
begin
  inherited Create;
  if not Assigned(AService) then
    raise EArgumentNilException.Create('AService');
  FService := AService;
  { Agent decisions use the explicit objective and audited CURRENT_STATE. Replaying
    conversational history on every decision duplicates context and token usage. }
  FHistory := [];
  FSettings := ASettings;
  FRunId := TGUID.NewGuid.ToString;
end;

function TRadIAAgentServiceDecisionProvider.BuildDecisionPrompt(
  const AContextJson: string;
  const AToolCatalogJson: string;
  const APlanApproved: Boolean;
  const AProjectCreation: Boolean
): string;
begin
  Result :=
    'You are the RadIA agent planner running inside RAD Studio. ' +
    'Choose exactly one next action for the objective and current state. ' +
    'Use only a tool from the supplied catalog. Never invent a tool. ' +
    'Return one JSON object and no markdown. Valid responses are: ' +
    '{"kind":"plan","steps":[{"title":"objective-specific step"}]}, ' +
    '{"kind":"tool","tool":"ToolName","arguments":{}}, ' +
    '{"kind":"tool","tool":"BuildProject","arguments":{},"completionMessage":"Work completed and built."}, ' +
    '{"kind":"complete","message":"summary"}, or ' +
    '{"kind":"fail","message":"reason"}. ' +
    'Prefer read-only inspection before mutation. Mutating and execution tools ' +
    'remain subject to RadIA consent and audit policies. After any source, ' +
    'project, or Designer mutation, inspect the applicable structured diagnostics. ' +
    'Run BuildProject only when CURRENT_STATE.executionContract.requireBuild is true. ' +
    'That flag gates validation after mutations; it does not require building a read-only objective. ' +
    'For a mutation that requires build, never complete while ' +
    'CURRENT_STATE.validation.buildPassed is false. Read-only objectives do ' +
    'not require BuildProject. For pure analysis, plan inspection and the answer; do not request ' +
    'compiler diagnostics or build unless the user explicitly requests them. ' +
    'BuildProject returns current build diagnostics; do not query stale compiler messages before every build. ' +
    'Call StartDebugging or runtime scenario tools ' +
    'only when the ' +
    'objective contains runtimeValidation="required". Keep a runtime failure ' +
    'separate from successful build evidence. Run RunDUnitXTests after a ' +
    'successful build only when CURRENT_STATE.executionContract.requireTests ' +
    'is true or the objective explicitly requests tests. Request ' +
    'GetCoverageSummary only when coverage is explicitly required and an ' +
    'authoritative report is available. If build or tests fail, ' +
    'inspect their structured ' +
    'result, prepare the smallest reviewable correction, request consent, ' +
    'apply it, and repeat. After PreparePatch succeeds, call ApplyPatch with ' +
    'the returned previewId unless the tool policy pauses for explicit consent. ' +
    'Never return complete while a prepared patch has not been applied. Do not ' +
    'repeat an unchanged patch or tool call. ' +
    'When GetToolResultRange returns hasMore=false, the requested range is ' +
    'complete. Do not request that artifact range again; continue with the ' +
    'next functional validation step. Each tool call must answer an unmet ' +
    'requirement or required validation gate. Reuse successful evidence in ' +
    'CURRENT_STATE, including evidenceMemory; recover an older artifact only when needed. ' +
    'Do not repeat read-only inspection unless state changed ' +
    'or the earlier result was incomplete. When the objective and required ' +
    'gates are satisfied, return complete without optional tool calls. ' +
    'When validation.canComplete is false, follow validation.nextRequiredAction. ' +
    'When writes are requested only in editor memory, do not save files merely to validate them.';
  Result := Result +
    ' For an explicit file or routine edit, use GetEditorContent for its exact ' +
    'buffer text and revision. Do not index or search the project just to read a known editor file. ' +
    'Navigate only if the returned fileName differs from the requested target. For read-only multi-file ' +
    'analysis of known files, use one GetEditorContent call with fileNames and maxTotalCharacters. ' +
    'This reads live buffers without per-file navigation. Use grouped index searches for discovery, ' +
    'not to read each already identified file separately. Honor truncated and remainingFileNames. ' +
    'Never reconstruct originalText or baseRevision from partial search snippets. ' +
    'For edits to multiple known files, prefer PrepareMultiFilePatch with files containing targetFile, ' +
    'baseRevision and the complete proposedContent, then ApplyMultiFilePatch using its previewId. ' +
    'Use the per-file proposedRevision values from the applied transaction for SaveTaskFiles. ' +
    'Before BuildProject after editor changes, prefer SaveTaskFiles for multiple changed task files. ' +
    'Supply fileNames and expectedRevisions arrays in matching order, using applied or fresh buffer revisions. ' +
    'Inspect every returned file saved flag; retry only unsaved task files. This does not require navigation. ' +
    'For one file, use SaveActiveFile with fileName and expectedRevision; navigate only if it is inactive. ' +
    'After ApplyPatch, expectedRevision is proposedRevision, never baseRevision. ' +
    'Copy preview identifiers and revisions exactly from tool results. If an identifier is rejected, ' +
    'reuse the exact prepared identifier; do not prepare the same unchanged patch again merely to retry it. ' +
    'Save only task files, never unrelated dirty buffers. ' +
    'Saving is prohibited when the objective requires editor-only changes or no file modifications. ' +
    'A disk build cannot validate unsaved buffer changes. If the same build error persists, compare ' +
    'the buffer revision and persistence evidence before further searches or another patch. ' +
    'After a successful save, build immediately without re-reading unchanged source. ' +
    'For editor-only changes, complete after applying the requested patch; stale compiler messages ' +
    'from earlier builds do not validate the new buffer.';
  Result := Result +
    ' For the final BuildProject, or final ApplyPatch/ApplyMultiFilePatch for editor-only work, include ' +
    'completionMessage in the tool decision when this is the last operation ' +
    'needed for the entire objective. The runtime completes only after tool success and all completion ' +
    'checks pass. Otherwise it continues normally. Do not claim unobserved warning counts or test results.';
  if not APlanApproved then
    Result := Result +
      'Before the first tool call, return a concise, objective-specific plan for approval. ' +
      'The initial tool catalog is intentionally empty; plan without executing tools. ' +
      'The relevant tool definitions will be supplied after plan approval. ' +
      'If CURRENT_STATE.plan is empty, return kind plan with a steps array. ' +
      'Cover the requested outcome, inspection, implementation, and validation. ' +
      'Preserve every explicit functional requirement from CURRENT_STATE.objective. ' +
      'Do not return a generic inspection-only plan for a creation or modification objective. ';
  if AProjectCreation then
    Result := Result +
      'For project creation, a successful build is the default final gate. ' +
      'After PreviewProjectTemplate, CreateProjectFromTemplate, OpenCreatedProject, ' +
      'and a successful BuildProject, complete immediately. ' +
      'Do not list, navigate to, read, or audit generated template files merely ' +
      'to reconfirm content already guaranteed by the reviewed template. ' +
      'Continue only for explicit tests, runtime validation, or another unmet result. ';
  Result := Result +
    sLineBreak +
    'TOOLS:' + sLineBreak + AToolCatalogJson + sLineBreak +
    'CURRENT_STATE:' + sLineBreak + AContextJson;
end;

class function TRadIAAgentServiceDecisionProvider.IncludeCatalogTool(
  const AName, AObjective, AContextJson: string): Boolean;
begin
  Result := IsResultRecoveryTool(AName) and AContextJson.Contains('"fullResultAvailable":true');
  if not Result then
    if AContextJson.Contains('Create a Delphi project from the user requirements.') then
      Result := IsProjectCreationTool(AName)
    else
      Result := IsRelevantTool(AName, AObjective);
  if SameText(AName, 'BuildProject') and AContextJson.Contains('"requireBuild":false') then
    Exit(False);
  if (SameText(AName, 'SaveActiveFile') or SameText(AName, 'SaveTaskFiles')) and
    TRadIAAgentExecutionContract.IsEditorOnlyObjective(AObjective) then
    Exit(False);
end;

class function TRadIAAgentServiceDecisionProvider.RepairPrompt(
  const APrompt: string; const ARepairFormat: Boolean): string;
begin
  Result := APrompt;
  if ARepairFormat then
    Result := Result + sLineBreak +
      'FORMAT REPAIR: the previous response was not a valid decision. Return exactly one valid JSON object. ' +
      'Use the unchanged CURRENT_STATE; do not repeat an already applied mutation. No markdown or trailing braces.';
end;

procedure RadIANormalizeCatalogSchema(const ATool: TJSONObject; const AName: string);
var
  LValue: TJSONValue;
  LSchema: TJSONValue;
  LPair: TJSONPair;
begin
  LValue := ATool.GetValue(AName);
  if not (LValue is TJSONString) then
    Exit;
  LSchema := TJSONObject.ParseJSONValue(LValue.Value);
  try
    if not (LSchema is TJSONObject) then
      Exit;
    LPair := ATool.RemovePair(AName);
    LPair.Free;
    ATool.AddPair(AName, LSchema);
    LSchema := nil;
  finally
    LSchema.Free;
  end;
end;

function TRadIAAgentServiceDecisionProvider.BuildRelevantToolCatalog(
  const AContextJson: string
): string;
var
  LFiltered: TJSONArray;
  LIndex: Integer;
  LItem: TJSONObject;
  LName: string;
  LObjective: string;
  LPair: TJSONPair;
  LParsed: TJSONValue;
  LSource: TJSONArray;
  LValue: TJSONValue;
begin
  Result := '[]';
  LParsed := TJSONObject.ParseJSONValue(FSettings.ToolCatalogJson);
  if not (LParsed is TJSONArray) then
  begin
    LParsed.Free;
    Exit;
  end;
  LSource := TJSONArray(LParsed);
  LFiltered := TJSONArray.Create;
  try
    LObjective := LowerCase(ExtractObjective(AContextJson));
    for LIndex := 0 to LSource.Count - 1 do
    begin
      if not (LSource[LIndex] is TJSONObject) then
        Continue;
      LItem := TJSONObject(LSource[LIndex]);
      LName := LItem.GetValue<string>('name', '');
      if not IncludeCatalogTool(LName, LObjective, AContextJson) then
        Continue;
      LValue := TJSONObject.ParseJSONValue(LItem.ToJSON);
      LPair := TJSONObject(LValue).RemovePair('version');
      LPair.Free;
      RadIANormalizeCatalogSchema(TJSONObject(LValue), 'inputSchema');
      RadIANormalizeCatalogSchema(TJSONObject(LValue), 'outputSchema');
      LFiltered.AddElement(LValue);
    end;
    if LFiltered.Count > 0 then
      Result := LFiltered.ToJSON;
  finally
    LFiltered.Free;
    LSource.Free;
  end;
end;

class function TRadIAAgentServiceDecisionProvider.ExtractObjective(
  const AContextJson: string
): string;
var
  LRoot: TJSONObject;
begin
  Result := AContextJson;
  LRoot := TJSONObject.ParseJSONValue(AContextJson) as TJSONObject;
  if not Assigned(LRoot) then
    Exit;
  try
    Result := LRoot.GetValue<string>('objective', '');
  finally
    LRoot.Free;
  end;
end;

class function TRadIAAgentServiceDecisionProvider.IsCoreAgentTool(
  const AName: string
): Boolean;
begin
  Result := IndexText(AName, [
    'GetActiveProject', 'GetIDEState', 'ListOpenFiles', 'ReadFile',
    'SearchInFiles', 'GetCompilerMessages', 'BuildProject', 'PreparePatch',
    'ApplyPatch', 'GetEditorContent', 'GetEditorSelection', 'GetActiveUnit',
    'NavigateToFile', 'SaveActiveFile', 'SaveTaskFiles',
    'PrepareMultiFilePatch', 'ApplyMultiFilePatch', 'RevertMultiFilePatch'
  ]) >= 0;
end;

class function TRadIAAgentServiceDecisionProvider.IsResultRecoveryTool(
  const AName: string
): Boolean;
begin
  Result := SameText(AName, 'GetToolResultSummary') or
    SameText(AName, 'GetToolResultRange');
end;

class function TRadIAAgentServiceDecisionProvider.ContainsAny(
  const AText: string;
  const AValues: array of string
): Boolean;
var
  LValue: string;
begin
  for LValue in AValues do
    if AText.Contains(LValue) then
      Exit(True);
  Result := False;
end;

class function TRadIAAgentServiceDecisionProvider.IsRelevantTool(
  const AName: string;
  const AContext: string
): Boolean;
var
  LName: string;
begin
  if IsCoreAgentTool(AName) then
    Exit(True);
  LName := LowerCase(AName);
  if MatchesToolFamily(AContext, LName, ['test', 'teste'], ['test']) then
    Exit(True);
  if MatchesToolFamily(AContext, LName, ['coverage', 'cobertura'], ['coverage']) then
    Exit(True);
  if MatchesToolFamily(
    AContext,
    LName,
    ['debug', 'runtime', 'depur', 'executar'],
    ['debug', 'runtime']
  ) then
    Exit(True);
  if MatchesToolFamily(
    AContext,
    LName,
    ['form', 'dfm', 'designer', 'tela', 'componente'],
    ['form', 'designer', 'component']
  ) then
    Exit(True);
  if MatchesToolFamily(
    AContext,
    LName,
    ['project', 'package', 'projeto', 'pacote'],
    ['project', 'package']
  ) then
    Exit(True);
  if MatchesToolFamily(
    AContext,
    LName,
    ['knowledge', 'document', 'conhecimento'],
    ['knowledge', 'document']
  ) then
    Exit(True);
  if MatchesToolFamily(
    AContext,
    LName,
    ['terminal', 'command', 'comando'],
    ['terminal', 'command']
  ) then
    Exit(True);
  if MatchesToolFamily(AContext, LName, ['git', 'commit'], ['git']) then
    Exit(True);
  Result := MatchesToolFamily(
    AContext,
    LName,
    ['install', 'dependency', 'instal', 'dependencia', 'dependência'],
    ['install', 'dependenc']
  );
end;

class function TRadIAAgentServiceDecisionProvider.MatchesToolFamily(
  const AContext: string;
  const AName: string;
  const AContextValues: array of string;
  const ANameValues: array of string
): Boolean;
begin
  Result := ContainsAny(AContext, AContextValues) and
    ContainsAny(AName, ANameValues);
end;

class function TRadIAAgentServiceDecisionProvider.IsProjectCreationTool(
  const AName: string
): Boolean;
begin
  Result := IndexText(AName, [
    'GetActiveProject', 'GetIDEState', 'GetGitStatus', 'ListOpenFiles',
    'GetInstallationHealth', 'DiagnoseDelphiDependencies',
    'GetKnowledgeStatus', 'SearchKnowledge', 'RetrieveKnowledge',
    'GetKnowledgeDocument', 'PreviewProjectTemplate',
    'CreateProjectFromTemplate', 'OpenCreatedProject',
    'ValidateCreatedProject', 'BuildProject', 'GetBuildStatus',
    'GetCompilerMessages', 'RunDUnitXTests', 'GetCoverageSummary',
    'StartDebugging', 'StopDebugging', 'GetDebuggerState',
    'GetRuntimeWindows', 'GetRuntimeControlTree',
    'PreviewRuntimeScenario', 'RunRuntimeScenario',
    'GetRuntimeScenarioStatus', 'CancelRuntimeScenario',
    'GetProjectHealth', 'GetToolResultRange'
  ]) >= 0;
end;

procedure TRadIAAgentServiceDecisionProvider.CancelDecision;
var
  LState: IRadIAAgentProviderWaitState;
begin
  TMonitor.Enter(Self);
  try
    Supports(
      FActiveWaitState,
      IRadIAAgentProviderWaitState,
      LState
    );
  finally
    TMonitor.Exit(Self);
  end;
  if Assigned(LState) then
    LState.Complete(
      '',
      'Agent decision was cancelled.',
      TTokenUsage.Empty,
      False
    );
  FService.CancelCurrentRequest;
end;

function TRadIAAgentServiceDecisionProvider.GetCompletionTokens: Integer;
begin
  Result := TInterlocked.CompareExchange(FCompletionTokens, 0, 0);
end;

function TRadIAAgentServiceDecisionProvider.GetPromptTokens: Integer;
begin
  Result := TInterlocked.CompareExchange(FPromptTokens, 0, 0);
end;

function TRadIAAgentServiceDecisionProvider.GetEstimatedCostMicros: Int64;
begin
  Result := FSettings.Pricing.EstimateCostMicros(
    GetPromptTokens,
    GetCompletionTokens
  );
end;

function TRadIAAgentServiceDecisionProvider.GetPricingConfigured: Boolean;
begin
  Result := FSettings.Pricing.IsConfigured;
end;

function TRadIAAgentServiceDecisionProvider.GetTotalTokens: Integer;
begin
  Result := GetPromptTokens + GetCompletionTokens;
end;

function TRadIAAgentServiceDecisionProvider.NextDecision(
  const AContextJson: string
): TRadIAAgentDecision;
begin
  try
    Result := RequestDecision(AContextJson, False);
  except
    on E: EConvertError do
      Result := RequestDecision(AContextJson, True);
  end;
end;

function TRadIAAgentServiceDecisionProvider.RequestDecision(
  const AContextJson: string;
  const ARepairFormat: Boolean
): TRadIAAgentDecision;
var
  LCatalog: string;
  LContextValue: TJSONValue;
  LError: string;
  LHistoryMessage: IRadIAChatMessage;
  LMetric: TRadIAAgentDecisionMetric;
  LPlanApproved: Boolean;
  LPrompt: string;
  LObjective: string;
  LState: IRadIAAgentProviderWaitState;
  LStepsValue: TJSONValue;
  LWaitResult: TWaitResult;
  LWatch: TStopwatch;
begin
  LMetric := Default(TRadIAAgentDecisionMetric);
  LMetric.RunId := FRunId;
  LMetric.DecisionIndex := TInterlocked.Increment(FDecisionIndex);
  LMetric.ContextCharacters := Length(AContextJson);
  LMetric.HistoryMessages := Length(FHistory);
  LMetric.Usage := TTokenUsage.Empty;
  LMetric.Outcome := 'providerError';
  LMetric.DecisionKind := 'unknown';
  LPlanApproved := False;
  for LHistoryMessage in FHistory do
    if Assigned(LHistoryMessage) then
      Inc(LMetric.HistoryCharacters, Length(LHistoryMessage.Content));
  LContextValue := TJSONObject.ParseJSONValue(AContextJson);
  try
    if LContextValue is TJSONObject then
    begin
      LMetric.RunId := TJSONObject(LContextValue).GetValue<string>('sessionId', '');
      if LMetric.RunId <> '' then
        LMetric.RunId := Copy(THashSHA2.GetHashString(LMetric.RunId), 1, 16)
      else
        LMetric.RunId := FRunId;
      LStepsValue := TJSONObject(LContextValue).GetValue('steps');
      LMetric.PlanCharacters := RadIAJsonFieldCharacters(TJSONObject(LContextValue), 'plan');
      LMetric.EvidenceCharacters := RadIAJsonFieldCharacters(TJSONObject(LContextValue), 'evidenceMemory');
      LMetric.RecentStepsCharacters := RadIAJsonFieldCharacters(TJSONObject(LContextValue), 'steps');
      LMetric.SummaryCharacters := RadIAJsonFieldCharacters(TJSONObject(LContextValue), 'periodicSummary');
      LPlanApproved := TJSONObject(LContextValue).GetValue<Boolean>(
        'planApproved', False
      );
      if LStepsValue is TJSONArray then
        LMetric.StepCount := TJSONArray(LStepsValue).Count;
    end;
  finally
    LContextValue.Free;
  end;
  LObjective := ExtractObjective(AContextJson);
  if LPlanApproved then
    LCatalog := BuildRelevantToolCatalog(AContextJson)
  else
    LCatalog := '[]';
  LPrompt := BuildDecisionPrompt(
    AContextJson,
    LCatalog,
    LPlanApproved,
    LObjective.Contains('Create a Delphi project from the user requirements.')
  );
  LMetric.CatalogCharacters := Length(LCatalog);
  LPrompt := RepairPrompt(LPrompt, ARepairFormat);
  LMetric.PromptCharacters := Length(LPrompt);
  LMetric.InstructionEnvelopeCharacters := Length(LPrompt) - Length(AContextJson) - Length(LCatalog);
  LMetric.FormatRepair := ARepairFormat;
  LWatch := TStopwatch.StartNew;
  LState := TRadIAAgentProviderWaitState.Create;
  TMonitor.Enter(Self);
  try
    FActiveWaitState := LState;
  finally
    TMonitor.Exit(Self);
  end;
  try
    TLogger.Log(
      Format(
        'Agent input: context=%d chars, tools=%d chars, history=state-only.',
        [
          Length(AContextJson),
          Length(LCatalog)
        ]
      ),
      'AgentTokens'
    );
    FService.SendPrompt(
      LPrompt,
      FHistory,
      procedure(
        const AResponse: string;
        const AError: string;
        AFromCache: Boolean;
        const AUsage: TTokenUsage
      )
      begin
        TInterlocked.Add(FPromptTokens, AUsage.PromptTokens);
        TInterlocked.Add(
          FCompletionTokens,
          AUsage.CompletionTokens
        );
        LState.Complete(AResponse, AError, AUsage, AFromCache);
      end,
      rpGeneralChat
    );
    LWaitResult := LState.WaitFor(FSettings.TimeoutMilliseconds);
    if LWaitResult <> wrSignaled then
    begin
      LMetric.Outcome := 'timeout';
      FService.CancelCurrentRequest;
      raise ERadIAAgentProviderTimeout.Create(
        'Agent decision timed out while waiting for the AI provider.'
      );
    end;
    LMetric.Usage := LState.GetUsage;
    LMetric.FromCache := LState.WasCached;
    LError := LState.GetError;
    if LError <> '' then
    begin
      if SameText(LError, 'Agent decision was cancelled.') then
        LMetric.Outcome := 'cancelled';
      raise Exception.Create('Agent provider failed: ' + LError);
    end;
    try
      Result := ParseDecision(LState.GetResponse);
    except
      LMetric.Outcome := 'parseError';
      raise;
    end;
    LMetric.Outcome := 'success';
    LMetric.DecisionKind := RadIAAgentDecisionKindName(Result.Kind);
  finally
    LMetric.DurationMilliseconds := LWatch.ElapsedMilliseconds;
    try
      LogRadIAAgentDecisionMetric(LMetric);
    except
      OutputDebugString(PChar('RadIA agent decision metrics logging failed.'));
    end;
    TMonitor.Enter(Self);
    try
      FActiveWaitState := nil;
    finally
      TMonitor.Exit(Self);
    end;
  end;
end;

class function TRadIAAgentServiceDecisionProvider.ParseDecision(
  const AResponse: string
): TRadIAAgentDecision;
var
  LArguments: TJSONValue;
  LFirstBrace: Integer;
  LJson: TJSONObject;
  LJsonText: string;
  LKind: string;
  LLastBrace: Integer;
  LMessage: string;
  LPlan: TJSONValue;
  LToolName: string;
begin
  LFirstBrace := Pos('{', AResponse);
  LLastBrace := LastDelimiter('}', AResponse);
  if (LFirstBrace = 0) or (LLastBrace < LFirstBrace) then
    raise EConvertError.Create(
      'Agent provider did not return a JSON decision.'
    );
  LJsonText := Copy(
    AResponse,
    LFirstBrace,
    LLastBrace - LFirstBrace + 1
  );
  LJson := TJSONObject.ParseJSONValue(LJsonText) as TJSONObject;
  if not Assigned(LJson) then
    raise EConvertError.Create(
      'Agent provider returned an invalid JSON decision.'
    );
  try
    LKind := LowerCase(Trim(LJson.GetValue<string>('kind', '')));
    if LKind = 'plan' then
    begin
      LPlan := LJson.GetValue('steps');
      if not Assigned(LPlan) or not (LPlan is TJSONArray) then
        raise EConvertError.Create(
          'Agent plan decision does not contain a steps array.'
        );
      LMessage := Trim(LJson.GetValue<string>('message', ''));
      Exit(TRadIAAgentDecision.Plan(LMessage, LPlan.ToJSON));
    end;
    if LKind = 'tool' then
    begin
      LToolName := Trim(LJson.GetValue<string>('tool', ''));
      LArguments := LJson.GetValue('arguments');
      if not Assigned(LArguments) then
        raise EConvertError.Create(
          'Agent tool decision does not contain arguments.'
        );
      Exit(TRadIAAgentDecision.CallToolWithCompletion(LToolName, LArguments.ToJSON,
        LJson.GetValue<string>('completionMessage', '')));
    end;

    LMessage := Trim(LJson.GetValue<string>('message', ''));
    if LKind = 'complete' then
      Exit(TRadIAAgentDecision.Complete(LMessage));
    if LKind = 'fail' then
      Exit(TRadIAAgentDecision.Fail(LMessage));
    raise EConvertError.Create(
      'Agent provider returned an unsupported decision kind.'
    );
  finally
    LJson.Free;
  end;
end;

end.
