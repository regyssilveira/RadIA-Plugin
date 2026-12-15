unit RadIA.Tests.AgentRuntime;

interface

uses
  System.Generics.Collections,
  System.SysUtils,
  DUnitX.TestFramework,
  RadIA.Core.AgentRuntime,
  RadIA.Core.Cache,
  RadIA.Core.Interfaces,
  RadIA.Core.HierarchicalSettings,
  RadIA.Core.TokenUsage,
  RadIA.Core.Types,
  RadIA.Core.Tools;

type
  TRadIAMockAgentDecisionProvider = class(
    TInterfacedObject,
    IRadIAAgentDecisionProvider
  )
  private
    FDecisions: TQueue<TRadIAAgentDecision>;
    FContextJson: string;
    FDelayMilliseconds: Cardinal;
  public
    constructor Create(const ADecisions: array of TRadIAAgentDecision);
    destructor Destroy; override;
    function NextDecision(
      const AContextJson: string
    ): TRadIAAgentDecision;
    property ContextJson: string read FContextJson;
    property DelayMilliseconds: Cardinal read FDelayMilliseconds
      write FDelayMilliseconds;
  end;

  TRadIAMockAgentToolExecutor = class(
    TInterfacedObject,
    IRadIAToolExecutor,
    IRadIAToolDescriptorProvider
  )
  private
    FCallCount: Integer;
    FResult: TRadIAToolResult;
    FOnExecute: TProc;
    FLastArgumentsJson: string;
    FLastToolName: string;
  public
    constructor Create(const AResult: TRadIAToolResult);
    function Execute(
      const ARequest: TRadIAToolRequest
    ): TRadIAToolResult;
    function TryGetToolDescriptor(
      const AName: string;
      out ADescriptor: TRadIAToolDescriptor
    ): Boolean;
    property CallCount: Integer read FCallCount;
    property OnExecute: TProc read FOnExecute write FOnExecute;
    property ToolResult: TRadIAToolResult read FResult write FResult;
    property LastArgumentsJson: string read FLastArgumentsJson;
    property LastToolName: string read FLastToolName;
  end;

  TRadIAMemoryAgentCheckpointStore = class(
    TInterfacedObject,
    IRadIAAgentCheckpointStore
  )
  private
    FSessionId: string;
    FSnapshotJson: string;
  public
    procedure Save(
      const ASessionId: string;
      const ASnapshotJson: string
    );
    function TryLoad(
      const ASessionId: string;
      out ASnapshotJson: string
    ): Boolean;
    procedure Delete(const ASessionId: string);
    property SnapshotJson: string read FSnapshotJson;
  end;

  TRadIAPausingAgentObserver = class(
    TInterfacedObject,
    IRadIAAgentObserver
  )
  private
    FRuntime: TRadIAAgentRuntime;
    FPauseOnToolStep: Boolean;
  public
    procedure AgentStateChanged(const ASnapshotJson: string);
    property Runtime: TRadIAAgentRuntime read FRuntime write FRuntime;
    property PauseOnToolStep: Boolean read FPauseOnToolStep
      write FPauseOnToolStep;
  end;

  TRadIAMockAgentService = class(TInterfacedObject, IRadIAService)
  private
    FResponse: string;
    FError: string;
    FHistoryMessageCount: Integer;
    FPrompt: string;
    FCancelled: Boolean;
    FUsage: TTokenUsage;
    FRepairResponse: string;
    FRequestCount: Integer;
  public
    constructor Create(
      const AResponse: string;
      const AError: string = ''
    );
    function GetEffectiveSystemPrompt: string;
    procedure ResolveParameters(
      const AProviderName: string;
      const AProfile: TAIRequestProfile;
      out ATemperature: Double;
      out AMaxTokens: Integer
    );
    function CreateActiveProvider: IRadIAProvider;
    function TrimHistory(
      const AHistory: TArray<IRadIAChatMessage>
    ): TArray<IRadIAChatMessage>;
    procedure SendPrompt(
      const APrompt: string;
      const AHistory: TArray<IRadIAChatMessage>;
      const ACallback: TCompletionCallback;
      const AProfile: TAIRequestProfile = rpGeneralChat
    );
    procedure SendPromptStream(
      const APrompt: string;
      const AHistory: TArray<IRadIAChatMessage>;
      const ACallback: TStreamChunkCallback;
      const AProfile: TAIRequestProfile = rpGeneralChat
    );
    procedure SendPromptStreamWithSettings(
      const APrompt: string;
      const AHistory: TArray<IRadIAChatMessage>;
      const ACallback: TStreamChunkCallback;
      const AProfile: TAIRequestProfile;
      const ASettings: TRadIAExecutionSettings
    );
    procedure CancelCurrentRequest;
    procedure ClearCache;
    function ListCacheEntries: TArray<TRadIACacheEntrySnapshot>;
    function RemoveCacheEntry(const AHash: string): Boolean;
    property Prompt: string read FPrompt;
    property HistoryMessageCount: Integer read FHistoryMessageCount;
    property Cancelled: Boolean read FCancelled;
    property Usage: TTokenUsage read FUsage write FUsage;
    property RepairResponse: string read FRepairResponse write FRepairResponse;
    property RequestCount: Integer read FRequestCount;
  end;

  TRadIAMockAgentMetricsLogger = class(TInterfacedObject, IRadIALogger)
  private
    FEntries: TList<string>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Configure(const AEnabled: Boolean; const APath: string; const AMaxSizeKB: Integer);
    procedure Log(const AMsg: string; const ATag: string = 'Debug');
    function LastRunSummary: string;
    property Entries: TList<string> read FEntries;
  end;

  [TestFixture]
  TTestRadIAAgentRuntime = class
  private
    function BuildSaveBoundaryArguments(const AScenario: string): string;
    function BuildSaveBoundaryDecisions(const AScenario, ASaveArguments: string): TArray<TRadIAAgentDecision>;
    function BuildSaveBoundaryGoal(const AScenario: string): string;
    procedure AssertDecisionContextBudgetAtStepCount(
      const AStepCount: Integer
    );
    procedure AssertLastRunSummary(
      const ALogger: TRadIAMockAgentMetricsLogger;
      const AStatus: string;
      const AStopReason: string
    );
    function NewRuntime(
      const AExecutor: IRadIAToolExecutor;
      const AProvider: IRadIAAgentDecisionProvider;
      const AStore: IRadIAAgentCheckpointStore;
      const AObserver: IRadIAAgentObserver = nil
    ): TRadIAAgentRuntime;
  public
    [Test]
    procedure TestLocalDiagnosticPersistsPauseAndResume;
    [Test]
    procedure TestToolCallThenComplete;
    [Test]
    procedure TestPreparedPatchCannotCompleteBeforeApply;
    [Test]
    procedure TestEquivalentReadArgumentsReuseEarlierEvidence;
    [Test]
    procedure TestMultiplePreparedPatchesMustAllBeApplied;
    [Test]
    [TestCase('EquivalentSingle', 'single,True')]
    [TestCase('EquivalentGroup', 'group,True')]
    [TestCase('DifferentTarget', 'target,False')]
    [TestCase('DifferentBase', 'base,False')]
    [TestCase('DifferentProposed', 'proposed,False')]
    [TestCase('MissingRevision', 'missing,False')]
    [TestCase('PartialGroup', 'partial,False')]
    procedure TestEquivalentPreparedPatchCompletion(const AScenario: string; const AEquivalent: Boolean);
    [Test]
    procedure TestStatusPollingDoesNotExtendProgressWindow;
    [TestCase('Patch', 'ApplyPatch')]
    [TestCase('FireDAC', 'ApplyFireDACFix')]
    [TestCase('FireDACUndo', 'RevertFireDACFix')]
    [TestCase('Designer', 'ApplyComponentProperty')]
    [TestCase('GroupUndo', 'RevertMultiFilePatch')]
    procedure TestMutationInvalidatesReusableRead(const AToolName: string);
    [Test]
    procedure TestCompletionRejectionsResetAfterNewProgress;
    [Test]
    procedure TestEditorOnlyObjectiveCompletesWithoutBuild;
    [Test]
    procedure TestMutationRequiresSuccessfulBuildBeforeCompletion;
    [Test]
    procedure TestProjectCreationRejectsCompletionBeforeRequiredJourney;
    [Test]
    procedure TestProjectCreationRequiresExecutionOnlyWhenExplicit;
    [Test]
    procedure TestProjectCreationDoesNotAutoCompleteBeforeRequestedTests;
    [Test]
    procedure TestValidationSnapshotIncludesBuildDUnitXAndCoverageEvidence;
    [Test]
    procedure TestFailedBuildRequiresCorrectionAndSuccessfulRebuild;
    [Test]
    procedure TestToolFailureIsAddedToDecisionContext;
    [Test]
    procedure TestDecisionContextCompactsWithoutChangingCheckpoint;
    [Test]
    procedure TestDecisionContextBudgetUsesRecoverableEnvelopes;
    [Test]
    [TestCase('SmallEditorRead', 'GetEditorContent,3800,120000,True')]
    [TestCase('LargeEditorRead', 'GetEditorContent,10000,120000,False')]
    [TestCase('TightContext', 'GetEditorContent,3800,16000,False')]
    [TestCase('OtherTool', 'ListOpenFiles,3800,120000,False')]
    procedure TestBalancedSourceReadAvoidsUnnecessaryRecovery(const AToolName: string;
      const AContentLength, AContextLimit: Integer; const AInline: Boolean);
    [Test]
    [TestCase('Patch', 'ApplyPatch,new')]
    [TestCase('UndoPatch', 'RevertPatch,base')]
    [TestCase('FireDAC', 'ApplyFireDACFix,new')]
    [TestCase('UndoFireDAC', 'RevertFireDACFix,base')]
    procedure TestTaskSaveUsesAppliedRevision(const AToolName, AExpectedRevision: string);
    [Test]
    [TestCase('Apply', 'ApplyMultiFilePatch,new')]
    [TestCase('Undo', 'RevertMultiFilePatch,base')]
    procedure TestBatchTaskSavePinsEachFile(const AToolName, AExpectedPrefix: string);
    [Test]
    [TestCase('NoMutation', 'read')]
    [TestCase('DifferentFile', 'other')]
    [TestCase('LaterUserRead', 'changed')]
    [TestCase('ExplicitObjectivePin', 'explicit')]
    [TestCase('MixedCaseObjectivePin', 'explicit-case')]
    [TestCase('ImplicitFile', 'implicit')]
    [TestCase('AtomicConflict', 'conflict')]
    [TestCase('AlreadySaved', 'saved')]
    [TestCase('LegacyUnpinned', 'unpinned')]
    procedure TestTaskSaveRevisionRepairKeepsBoundaries(const AScenario: string);
    [Test]
    procedure TestDecisionContextBudgetAcrossRequiredStepCounts;
    [Test]
    procedure TestContinuesAfterSuccessfulStepWindow;
    [Test]
    procedure TestStopsAfterStepWindowWithoutProgress;
    [Test]
    procedure TestCompletesBeyondStepWindowWithoutTokenBudget;
    [Test]
    procedure TestStopsRepeatedSuccessfulResultsAtSecondWindow;
    [Test]
    procedure TestResumesCheckpointAtProgressWindowBoundary;
    [Test]
    procedure TestRepeatedBuildsDoNotRenewProgressWindow;
    [Test]
    procedure TestDistinctSuccessfulMutationsRenewProgressWindow;
    [Test]
    procedure TestStopsRepeatedToolCalls;
    [Test]
    procedure TestReusesSuccessfulRepeatedToolCall;
    [Test]
    procedure TestRecoversDuplicateCompletedArtifactRange;
    [Test]
    procedure TestReportsDestinationRecoveryAfterExistingDirectory;
    [Test]
    procedure TestPauseAndResumeFromCheckpoint;
    [Test]
    procedure TestReplayStepAppendsAuditedPausedResult;
    [Test]
    procedure TestCancelRequestedByExecutingTool;
    [Test]
    procedure TestFileStoreRejectsUnsafeSessionId;
    [Test]
    procedure TestFileStoreSearchesSafeCheckpointSummaries;
    [Test]
    procedure TestFileStoreFiltersApprovedCompletedHistoryByProject;
    [Test]
    procedure TestFileStoreUpdatesOnlyPendingValidatedPlan;
    [Test]
    procedure TestProviderParsesToolDecision;
    [Test]
    procedure TestProviderParsesFencedCompletion;
    [Test]
    procedure TestProviderParsesPlan;
    [Test]
    procedure TestProviderRejectsInvalidDecision;
    [Test]
    procedure TestProviderBuildsDecisionFromService;
    [Test]
    procedure TestProviderRepairsFormatOnceWithoutReplayingTools;
    [Test]
    procedure TestRealEditorToolsRemainAvailableWithPinnedSave;
    [TestCase('Save', 'SaveActiveFile')]
    [TestCase('BatchSave', 'SaveTaskFiles')]
    [TestCase('Build', 'BuildProject')]
    procedure TestEditorOnlyObjectiveRejectsSaveBeforeExecution(const AToolName: string);
    [TestCase('SameSource', 'False')]
    [TestCase('ChangedRevision', 'True')]
    procedure TestEquivalentKnowledgeQueriesDoNotRenewProgress(const AChangedRevision: Boolean);
    [Test]
    procedure TestSaveInvalidatesReusableDiskReads;
    [TestCase('Patch', 'ApplyPatch')]
    [TestCase('PatchUndo', 'RevertPatch')]
    [TestCase('FireDAC', 'ApplyFireDACFix')]
    [TestCase('FireDACUndo', 'RevertFireDACFix')]
    procedure TestDiskBuildWaitsForTaskPersistence(const AToolName: string);
    [Test]
    procedure TestBatchPartialSaveKeepsBuildBlocked;
    [Test]
    procedure TestMultiFilePatchRequiresAllFilesSaved;
    [Test]
    procedure TestRevertedMultiFilePatchMustBeSavedBeforeBuild;
    [TestCase('Property', 'ApplyComponentProperty')]
    [TestCase('Layout', 'ApplyComponentLayout')]
    [TestCase('Component', 'ApplyFormComponentChange')]
    [TestCase('Handler', 'ApplyFormEventHandler')]
    procedure TestDesignerMutationInvalidatesEarlierBuild(const AToolName: string);
    [TestCase('Success', 'True')]
    [TestCase('Failure', 'False')]
    procedure TestToolCompletionRequiresSuccessfulApplication(const ASuccess: Boolean);
    [Test]
    procedure TestToolCompletionCannotSkipRequiredBuild;
    [Test]
    procedure TestCompactionPreservesPinnedPersistenceMetadata;
    [Test]
    procedure TestProviderLimitsProjectCreationToolCatalog;
    [Test]
    procedure TestProviderDoesNotExpandCatalogFromToolResults;
    [Test]
    procedure TestDecisionPromptOmitsCatalogVersionAndApprovedPlanInstructions;
    [Test]
    procedure TestDecisionMetricsReportUsageWithoutPrompt;
    [Test]
    procedure TestToolMetricsExcludeArgumentsAndResults;
    [Test]
    procedure TestRunSummaryExplainsOutcomeWithoutSensitiveContent;
    [Test]
    procedure TestRunSummaryClassifiesIncompleteDecisionMatrix;
    [Test]
    procedure TestControllerRunsAgentAsynchronously;
    [Test]
    procedure TestControllerCancellationUnblocksProviderWait;
    [Test]
    procedure TestTokenBudgetStopsBeforePlanExecution;
    [Test]
    procedure TestZeroTokenBudgetAllowsUnlimitedRun;
    [Test]
    procedure TestDurationBudgetStopsAfterSlowDecision;
    [Test]
    procedure TestCostBudgetStopsBeforePlanExecution;
    [Test]
    procedure TestPricingCatalogResolvesWildcardModel;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.SyncObjs,
  Winapi.Windows,
  RadIA.Core.AgentDiagnostic,
  RadIA.Core.AgentController,
  RadIA.Core.ChatMessage,
  RadIA.Core.AgentResultStore,
  RadIA.Core.AgentPricing,
  RadIA.Core.AgentProvider,
  RadIA.Core.Logger,
  RadIA.Core.ResultCompactor;

constructor TRadIAMockAgentMetricsLogger.Create;
begin
  inherited Create;
  FEntries := TList<string>.Create;
end;

destructor TRadIAMockAgentMetricsLogger.Destroy;
begin
  FEntries.Free;
  inherited Destroy;
end;

procedure TRadIAMockAgentMetricsLogger.Configure(
  const AEnabled: Boolean;
  const APath: string;
  const AMaxSizeKB: Integer
);
begin
  // Configuration is irrelevant to the in-memory logger.
end;

procedure TRadIAMockAgentMetricsLogger.Log(const AMsg, ATag: string);
begin
  if ATag = 'AgentMetrics' then
    FEntries.Add(AMsg);
end;

function TRadIAMockAgentMetricsLogger.LastRunSummary: string;
var
  LIndex: Integer;
begin
  Result := '';
  for LIndex := FEntries.Count - 1 downto 0 do
    if Pos('"event":"agentRunSummary"', FEntries[LIndex]) > 0 then
      Exit(FEntries[LIndex]);
end;

procedure TTestRadIAAgentRuntime.AssertLastRunSummary(
  const ALogger: TRadIAMockAgentMetricsLogger;
  const AStatus: string;
  const AStopReason: string
);
var
  LSummary: string;
begin
  LSummary := ALogger.LastRunSummary;
  Assert.IsNotEmpty(LSummary);
  Assert.Contains(LSummary, '"status":"' + AStatus + '"');
  Assert.Contains(LSummary, '"stopReason":"' + AStopReason + '"');
end;

procedure TTestRadIAAgentRuntime.AssertDecisionContextBudgetAtStepCount(
  const AStepCount: Integer
);
var
  LCheckpointDirectory: string;
  LDecisions: TArray<TRadIAAgentDecision>;
  LExecutor: IRadIAToolExecutor;
  LIndex: Integer;
  LLimits: TRadIAAgentLimits;
  LProvider: IRadIAAgentDecisionProvider;
  LProviderObject: TRadIAMockAgentDecisionProvider;
  LResultDirectory: string;
  LResultStore: IRadIAAgentResultStore;
  LRuntime: TRadIAAgentRuntime;
  LStore: IRadIAAgentCheckpointStore;
  LSessionId: string;
  LToolStepCount: Integer;
begin
  LSessionId := 'budget-steps-' + IntToStr(AStepCount);
  LCheckpointDirectory := TPath.Combine(
    TPath.GetTempPath,
    'RadIA-BudgetMatrixCheckpoint-' + TGUID.NewGuid.ToString
  );
  LResultDirectory := TPath.Combine(
    TPath.GetTempPath,
    'RadIA-BudgetMatrixResult-' + TGUID.NewGuid.ToString
  );
  LToolStepCount := Max(0, AStepCount - 1);
  SetLength(LDecisions, LToolStepCount + 2);
  LDecisions[0] := TRadIAAgentDecision.Plan(
    'Approve.',
    '[{"title":"Read bounded results"}]'
  );
  for LIndex := 1 to LToolStepCount do
    LDecisions[LIndex] := TRadIAAgentDecision.CallTool(
      'GetEditorContent',
      Format('{"step":%d}', [LIndex])
    );
  LDecisions[High(LDecisions)] := TRadIAAgentDecision.Complete('Done.');
  LExecutor := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded(
      '{"content":"' + StringOfChar('x', 10000) + '"}'
    )
  );
  LProviderObject := TRadIAMockAgentDecisionProvider.Create(LDecisions);
  LProvider := LProviderObject;
  LStore := TRadIAAgentFileCheckpointStore.Create(LCheckpointDirectory);
  LResultStore := TRadIAAgentFileResultStore.Create(LResultDirectory);
  LRuntime := TRadIAAgentRuntime.Create(
    LExecutor,
    LProvider,
    LStore,
    nil,
    TRadIAResultCompactor.Create,
    LResultStore
  );
  try
    LLimits := TRadIAAgentLimits.Create(
      Max(AStepCount, 1),
      3,
      60000,
      0,
      0,
      16000
    );
    LRuntime.Start('Respect context budget.', LSessionId, 'project', LLimits);
    LRuntime.Resume(LSessionId);
    Assert.IsTrue(
      Length(LProviderObject.ContextJson) <= 16000,
      Format('Context exceeded budget at %d steps.', [AStepCount])
    );
    if LToolStepCount > 0 then
      Assert.Contains(LProviderObject.ContextJson, 'GetToolResultRange');
  finally
    LRuntime.Free;
    if TDirectory.Exists(LCheckpointDirectory) then
      TDirectory.Delete(LCheckpointDirectory, True);
    if TDirectory.Exists(LResultDirectory) then
      TDirectory.Delete(LResultDirectory, True);
  end;
end;

procedure TTestRadIAAgentRuntime.TestDecisionContextBudgetAcrossRequiredStepCounts;
var
  LStepCount: Integer;
begin
  for LStepCount in [1, 10, 50, 100] do
    AssertDecisionContextBudgetAtStepCount(LStepCount);
end;

{ TRadIAMockAgentDecisionProvider }

constructor TRadIAMockAgentDecisionProvider.Create(
  const ADecisions: array of TRadIAAgentDecision
);
var
  LDecision: TRadIAAgentDecision;
begin
  inherited Create;
  FDecisions := TQueue<TRadIAAgentDecision>.Create;
  for LDecision in ADecisions do
    FDecisions.Enqueue(LDecision);
end;

destructor TRadIAMockAgentDecisionProvider.Destroy;
begin
  FDecisions.Free;
  inherited Destroy;
end;

function TRadIAMockAgentDecisionProvider.NextDecision(
  const AContextJson: string
): TRadIAAgentDecision;
begin
  FContextJson := AContextJson;
  if FDelayMilliseconds > 0 then
    TThread.Sleep(FDelayMilliseconds);
  if FDecisions.Count = 0 then
    Exit(TRadIAAgentDecision.Fail('No mock decision is available.'));
  Result := FDecisions.Dequeue;
end;

{ TRadIAMockAgentToolExecutor }

constructor TRadIAMockAgentToolExecutor.Create(
  const AResult: TRadIAToolResult
);
begin
  inherited Create;
  FResult := AResult;
end;

function TRadIAMockAgentToolExecutor.Execute(
  const ARequest: TRadIAToolRequest
): TRadIAToolResult;
begin
  FLastArgumentsJson := ARequest.ArgumentsJson;
  FLastToolName := ARequest.ToolName;
  Inc(FCallCount);
  if Assigned(FOnExecute) then
    FOnExecute;
  Result := FResult;
end;

function TRadIAMockAgentToolExecutor.TryGetToolDescriptor(
  const AName: string;
  out ADescriptor: TRadIAToolDescriptor
): Boolean;
var
  LRisk: TRadIAToolRisk;
begin
  Result := Trim(AName) <> '';
  if SameText(AName, 'ApplyPatch') then
    LRisk := trReversibleWrite
  else if SameText(AName, 'BuildProject') or
    SameText(AName, 'RunDUnitXTests') then
    LRisk := trExecution
  else
    LRisk := trReadOnly;
  ADescriptor := TRadIAToolDescriptor.Create(
    AName,
    '1.0.0',
    'Mock agent tool.',
    '{}',
    '{}',
    LRisk
  );
end;

{ TRadIAMemoryAgentCheckpointStore }

procedure TRadIAMemoryAgentCheckpointStore.Delete(
  const ASessionId: string
);
begin
  if FSessionId = ASessionId then
  begin
    FSessionId := '';
    FSnapshotJson := '';
  end;
end;

procedure TRadIAMemoryAgentCheckpointStore.Save(
  const ASessionId: string;
  const ASnapshotJson: string
);
begin
  FSessionId := ASessionId;
  FSnapshotJson := ASnapshotJson;
end;

function TRadIAMemoryAgentCheckpointStore.TryLoad(
  const ASessionId: string;
  out ASnapshotJson: string
): Boolean;
begin
  Result := (FSessionId = ASessionId) and (FSnapshotJson <> '');
  if Result then
    ASnapshotJson := FSnapshotJson
  else
    ASnapshotJson := '';
end;

{ TRadIAPausingAgentObserver }

procedure TRadIAPausingAgentObserver.AgentStateChanged(
  const ASnapshotJson: string
);
begin
  if FPauseOnToolStep and ASnapshotJson.Contains('"index":1') then
  begin
    FPauseOnToolStep := False;
    FRuntime.RequestPause;
  end;
end;

{ TRadIAMockAgentService }

constructor TRadIAMockAgentService.Create(
  const AResponse: string;
  const AError: string
);
begin
  inherited Create;
  FResponse := AResponse;
  FError := AError;
end;

procedure TRadIAMockAgentService.CancelCurrentRequest;
begin
  FCancelled := True;
end;

procedure TRadIAMockAgentService.ClearCache;
begin
  if True then ; // The mock does not maintain a response cache.
end;

function TRadIAMockAgentService.ListCacheEntries:
  TArray<TRadIACacheEntrySnapshot>;
begin
  Result := [];
end;

function TRadIAMockAgentService.RemoveCacheEntry(
  const AHash: string
): Boolean;
begin
  Result := False;
end;

function TRadIAMockAgentService.CreateActiveProvider: IRadIAProvider;
begin
  Result := nil;
end;

function TRadIAMockAgentService.GetEffectiveSystemPrompt: string;
begin
  Result := '';
end;

procedure TRadIAMockAgentService.ResolveParameters(
  const AProviderName: string;
  const AProfile: TAIRequestProfile;
  out ATemperature: Double;
  out AMaxTokens: Integer
);
begin
  ATemperature := 0;
  AMaxTokens := 100;
end;

procedure TRadIAMockAgentService.SendPrompt(
  const APrompt: string;
  const AHistory: TArray<IRadIAChatMessage>;
  const ACallback: TCompletionCallback;
  const AProfile: TAIRequestProfile
);
begin
  FPrompt := APrompt;
  Inc(FRequestCount);
  if (FRequestCount = 2) and (FRepairResponse <> '') then
    FResponse := FRepairResponse;
  FHistoryMessageCount := Length(AHistory);
  if FResponse = '__wait__' then
    Exit;
  ACallback(
    FResponse,
    FError,
    False,
    FUsage
  );
end;

procedure TRadIAMockAgentService.SendPromptStream(
  const APrompt: string;
  const AHistory: TArray<IRadIAChatMessage>;
  const ACallback: TStreamChunkCallback;
  const AProfile: TAIRequestProfile
);
begin
  ACallback(FResponse, True, FError);
end;

procedure TRadIAMockAgentService.SendPromptStreamWithSettings(
  const APrompt: string;
  const AHistory: TArray<IRadIAChatMessage>;
  const ACallback: TStreamChunkCallback;
  const AProfile: TAIRequestProfile;
  const ASettings: TRadIAExecutionSettings
);
begin
  SendPromptStream(APrompt, AHistory, ACallback, AProfile);
end;

function TRadIAMockAgentService.TrimHistory(
  const AHistory: TArray<IRadIAChatMessage>
): TArray<IRadIAChatMessage>;
begin
  Result := Copy(AHistory);
end;

{ TTestRadIAAgentRuntime }

procedure TTestRadIAAgentRuntime.TestLocalDiagnosticPersistsPauseAndResume;
var
  LCheckpointDirectory: string;
  LCheckpointPath: string;
  LExecutor: IRadIAToolExecutor;
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LSnapshot: string;
begin
  LCheckpointDirectory := TPath.Combine(
    TPath.GetTempPath,
    'RadIA-AgentDiagnostic-' + TGUID.NewGuid.ToString
  );
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded(
      '{"version":"Delphi Test","platform":"Win32"}'
    )
  );
  LExecutor := LExecutorObject;
  try
    RunRadIAAgentRuntimeDiagnostic(
      LExecutor,
      LCheckpointDirectory
    );
    Assert.AreEqual(1, LExecutorObject.CallCount);
    LCheckpointPath := TPath.Combine(
      LCheckpointDirectory,
      'radia-agent-runtime-smoke.json'
    );
    Assert.IsTrue(TFile.Exists(LCheckpointPath));
    LSnapshot := TFile.ReadAllText(LCheckpointPath, TEncoding.UTF8);
    Assert.Contains(LSnapshot, '"status":"completed"');
    Assert.Contains(LSnapshot, '"toolName":"GetIDEState"');
  finally
    LExecutor := nil;
    if TDirectory.Exists(LCheckpointDirectory) then
      TDirectory.Delete(LCheckpointDirectory, True);
  end;
end;

function TTestRadIAAgentRuntime.NewRuntime(
  const AExecutor: IRadIAToolExecutor;
  const AProvider: IRadIAAgentDecisionProvider;
  const AStore: IRadIAAgentCheckpointStore;
  const AObserver: IRadIAAgentObserver
): TRadIAAgentRuntime;
begin
  Result := TRadIAAgentRuntime.Create(
    AExecutor,
    AProvider,
    AStore,
    AObserver
  );
end;

procedure TTestRadIAAgentRuntime.TestCancelRequestedByExecutingTool;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LLogger: IRadIALogger;
  LLoggerObject: TRadIAMockAgentMetricsLogger;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LLoggerObject := TRadIAMockAgentMetricsLogger.Create;
  LLogger := LLoggerObject;
  TLogger.SetActiveLogger(LLogger);
  try
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{}')
  );
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Approve cancellation plan.',
      '[{"title":"Run cancellable tool"}]'
    ),
    TRadIAAgentDecision.CallTool('ReadFile', '{}'),
    TRadIAAgentDecision.Complete('Unexpected completion.')
  ]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Cancel safely.',
      'cancel-session',
      'project',
      TRadIAAgentLimits.Default
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LExecutorObject.OnExecute :=
      procedure
      begin
        LRuntime.RequestCancel;
      end;
    LResult := LRuntime.Resume('cancel-session');
    Assert.AreEqual(asCancelled, LResult.Status);
    Assert.AreEqual(1, LResult.StepCount);
    AssertLastRunSummary(LLoggerObject, 'cancelled', 'cancelled');
  finally
    LRuntime.Free;
  end;
  finally
    TLogger.SetActiveLogger(TConcreteLogger.Create);
  end;
end;

procedure TTestRadIAAgentRuntime.TestFileStoreRejectsUnsafeSessionId;
var
  LDirectory: string;
  LStore: IRadIAAgentCheckpointStore;
begin
  LDirectory := TPath.Combine(TPath.GetTempPath, 'radia-agent-tests');
  LStore := TRadIAAgentFileCheckpointStore.Create(LDirectory);
  Assert.WillRaise(
    procedure
    begin
      LStore.Save('../unsafe', '{}');
    end,
    EArgumentException
  );
end;

procedure TTestRadIAAgentRuntime.TestFileStoreSearchesSafeCheckpointSummaries;
var
  LDirectory: string;
  LRuns: TArray<TRadIAAgentCheckpointSummary>;
  LStore: TRadIAAgentFileCheckpointStore;
begin
  LDirectory := TPath.Combine(
    TPath.GetTempPath,
    'radia-agent-search-' + TGUID.NewGuid.ToString
  );
  LStore := TRadIAAgentFileCheckpointStore.Create(LDirectory);
  try
    LStore.Save(
      'build-session',
      '{"sessionId":"build-session","objective":"Repair build",' +
      '"projectId":"C:\\Work\\Sample.dproj","planApproved":true,' +
      '"status":"completed","steps":[{"arguments":"secret"}]}'
    );
    LStore.Save(
      'review-session',
      '{"sessionId":"review-session","objective":"Review source",' +
      '"status":"paused","steps":[]}'
    );
    TFile.WriteAllText(
      TPath.Combine(LDirectory, 'corrupt.json'),
      'not-json',
      TEncoding.UTF8
    );

    LRuns := LStore.Search('BUILD');

    Assert.AreEqual<Integer>(1, Length(LRuns));
    Assert.AreEqual('build-session', LRuns[0].SessionId);
    Assert.AreEqual('Repair build', LRuns[0].Objective);
    Assert.AreEqual('completed', LRuns[0].Status);
    Assert.AreEqual('C:\Work\Sample.dproj', LRuns[0].ProjectId);
    Assert.IsTrue(LRuns[0].PlanApproved);
    Assert.AreEqual(1, LRuns[0].StepCount);
    Assert.IsNotEmpty(LRuns[0].UpdatedAtUtc);
  finally
    LStore.Free;
    if TDirectory.Exists(LDirectory) then
      TDirectory.Delete(LDirectory, True);
  end;
end;

procedure TTestRadIAAgentRuntime.
  TestFileStoreFiltersApprovedCompletedHistoryByProject;
var
  LDirectory: string;
  LRuns: TArray<TRadIAAgentCheckpointSummary>;
  LStore: TRadIAAgentFileCheckpointStore;
begin
  LDirectory := TPath.Combine(
    TPath.GetTempPath,
    'radia-approved-history-' + TGUID.NewGuid.ToString
  );
  LStore := TRadIAAgentFileCheckpointStore.Create(LDirectory);
  try
    LStore.Save(
      'approved-complete',
      '{"sessionId":"approved-complete","projectId":"project-a",' +
      '"objective":"Repair approved build","status":"completed",' +
      '"planApproved":true,"steps":[]}'
    );
    LStore.Save(
      'unapproved-complete',
      '{"sessionId":"unapproved-complete","projectId":"project-a",' +
      '"objective":"Unapproved","status":"completed",' +
      '"planApproved":false,"steps":[]}'
    );
    LStore.Save(
      'approved-paused',
      '{"sessionId":"approved-paused","projectId":"project-a",' +
      '"objective":"Paused","status":"paused",' +
      '"planApproved":true,"steps":[]}'
    );
    LStore.Save(
      'other-project',
      '{"sessionId":"other-project","projectId":"project-b",' +
      '"objective":"Other project","status":"completed",' +
      '"planApproved":true,"steps":[]}'
    );

    LRuns := LStore.SearchApproved('project-a', 10);

    Assert.AreEqual<Integer>(1, Length(LRuns));
    Assert.AreEqual('approved-complete', LRuns[0].SessionId);
    Assert.AreEqual('Repair approved build', LRuns[0].Objective);
    Assert.AreEqual('project-a', LRuns[0].ProjectId);
    Assert.IsTrue(LRuns[0].PlanApproved);
    Assert.AreEqual<Integer>(
      0,
      Length(LStore.SearchApproved('project-b', 0))
    );
  finally
    LStore.Free;
    if TDirectory.Exists(LDirectory) then
      TDirectory.Delete(LDirectory, True);
  end;
end;

procedure TTestRadIAAgentRuntime.TestFileStoreUpdatesOnlyPendingValidatedPlan;
var
  LDirectory: string;
  LInvalidRejected: Boolean;
  LRoot: TJSONObject;
  LSnapshot: string;
  LStore: TRadIAAgentFileCheckpointStore;
begin
  LDirectory := TPath.Combine(
    TPath.GetTempPath,
    'radia-agent-plan-' + TGUID.NewGuid.ToString
  );
  LStore := TRadIAAgentFileCheckpointStore.Create(LDirectory);
  try
    LStore.Save(
      'plan-session',
      '{"schemaVersion":1,"sessionId":"plan-session",' +
      '"status":"awaitingApproval","planApproved":false,' +
      '"message":"Approve","plan":[{"title":"Old"}],"steps":[]}'
    );

    LSnapshot := LStore.UpdatePlan(
      'plan-session',
      '[{"title":"Inspect","description":"Read active project"},' +
      '{"title":"Validate","description":"Build and test"}]'
    );
    LRoot := TJSONObject.ParseJSONValue(LSnapshot) as TJSONObject;
    try
      Assert.AreEqual(
        'Plan updated and awaiting approval.',
        LRoot.GetValue<string>('message')
      );
      Assert.AreEqual<Integer>(
        2,
        LRoot.GetValue<TJSONArray>('plan').Count
      );
      Assert.IsFalse(LRoot.GetValue<Boolean>('planApproved'));
    finally
      LRoot.Free;
    end;

    LInvalidRejected := False;
    try
      LStore.UpdatePlan('plan-session', '[{"title":""}]');
    except
      on EArgumentException do
        LInvalidRejected := True;
    end;
    Assert.IsTrue(LInvalidRejected);
  finally
    LStore.Free;
    if TDirectory.Exists(LDirectory) then
      TDirectory.Delete(LDirectory, True);
  end;
end;

procedure TTestRadIAAgentRuntime.TestDurationBudgetStopsAfterSlowDecision;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LLogger: IRadIALogger;
  LLoggerObject: TRadIAMockAgentMetricsLogger;
  LProviderObject: TRadIAMockAgentDecisionProvider;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
  LStore: IRadIAAgentCheckpointStore;
begin
  LLoggerObject := TRadIAMockAgentMetricsLogger.Create;
  LLogger := LLoggerObject;
  TLogger.SetActiveLogger(LLogger);
  try
  LProviderObject := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Slow plan.',
      '[{"title":"Inspect"}]'
    )
  ]);
  LProviderObject.DelayMilliseconds := 1050;
  LProvider := LProviderObject;
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{}')
  );
  LExecutor := LExecutorObject;
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Respect duration budget.',
      'duration-budget-session',
      'project',
      TRadIAAgentLimits.Create(10, 3, 1000, 1000)
    );

    Assert.AreEqual(asFailed, LResult.Status);
    Assert.Contains(LResult.Message, 'duration limit');
    Assert.AreEqual(0, LExecutorObject.CallCount);
    AssertLastRunSummary(LLoggerObject, 'failed', 'durationLimit');
  finally
    LRuntime.Free;
  end;
  finally
    TLogger.SetActiveLogger(TConcreteLogger.Create);
  end;
end;

procedure TTestRadIAAgentRuntime.TestCostBudgetStopsBeforePlanExecution;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LLogger: IRadIALogger;
  LLoggerObject: TRadIAMockAgentMetricsLogger;
  LPricing: TRadIAAgentPricing;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
  LServiceObject: TRadIAMockAgentService;
  LService: IRadIAService;
  LStore: IRadIAAgentCheckpointStore;
  LUsage: TTokenUsage;
begin
  LLoggerObject := TRadIAMockAgentMetricsLogger.Create;
  LLogger := LLoggerObject;
  TLogger.SetActiveLogger(LLogger);
  try
  LServiceObject := TRadIAMockAgentService.Create(
    '{"kind":"plan","message":"Plan.",' +
    '"steps":[{"title":"Inspect"}]}'
  );
  LUsage := TTokenUsage.Empty;
  LUsage.PromptTokens := 4;
  LUsage.CompletionTokens := 2;
  LUsage.TotalTokens := 6;
  LServiceObject.Usage := LUsage;
  LService := LServiceObject;
  LPricing := TRadIAAgentPricing.Create(
    'TestProvider',
    'test-model',
    1,
    1
  );
  LProvider := TRadIAAgentServiceDecisionProvider.Create(
    LService,
    [],
    TRadIAAgentProviderSettings.WithPricing('[]', LPricing)
  );
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{}')
  );
  LExecutor := LExecutorObject;
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Respect cost budget.',
      'cost-budget-session',
      'project',
      TRadIAAgentLimits.Create(10, 3, 60000, 1000, 5)
    );

    Assert.AreEqual(asFailed, LResult.Status);
    Assert.Contains(LResult.Message, 'cost limit');
    Assert.AreEqual(0, LExecutorObject.CallCount);
    Assert.Contains(LRuntime.SnapshotJson, '"estimatedCostMicros":6');
    AssertLastRunSummary(LLoggerObject, 'failed', 'costBudget');
  finally
    LRuntime.Free;
  end;
  finally
    TLogger.SetActiveLogger(TConcreteLogger.Create);
  end;
end;

procedure TTestRadIAAgentRuntime.TestPricingCatalogResolvesWildcardModel;
var
  LCatalog: TRadIAAgentPricingCatalog;
  LDirectory: string;
  LFileName: string;
  LPricing: TRadIAAgentPricing;
begin
  LDirectory := TPath.Combine(
    TPath.GetTempPath,
    'radia-pricing-' + TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '')
  );
  LFileName := TPath.Combine(LDirectory, 'agent-pricing.json');
  TDirectory.CreateDirectory(LDirectory);
  try
    TFile.WriteAllText(
      LFileName,
      '{"schemaVersion":1,"currency":"USD","defaultRunBudgetUsd":2.5,' +
      '"prices":[{"provider":"TestProvider","model":"*",' +
      '"inputUsdPerMillionTokens":1.5,' +
      '"outputUsdPerMillionTokens":3.0},' +
      '{"provider":"TestProvider","model":"any-model",' +
      '"inputUsdPerMillionTokens":4.0,' +
      '"outputUsdPerMillionTokens":5.0}]}',
      TEncoding.UTF8
    );
    LCatalog := TRadIAAgentPricingCatalog.Create(LFileName);
    try
      Assert.IsTrue(
        LCatalog.TryResolve('TestProvider', 'any-model', LPricing)
      );
      Assert.AreEqual(Int64(2500000), LCatalog.DefaultRunBudgetMicros);
      Assert.AreEqual(Int64(18), LPricing.EstimateCostMicros(2, 2));
      Assert.IsTrue(
        LCatalog.TryResolve('TestProvider', 'other-model', LPricing)
      );
      Assert.AreEqual(Int64(9), LPricing.EstimateCostMicros(2, 2));
    finally
      LCatalog.Free;
    end;
  finally
    if TDirectory.Exists(LDirectory) then
      TDirectory.Delete(LDirectory, True);
  end;
end;

procedure TTestRadIAAgentRuntime.TestControllerRunsAgentAsynchronously;
var
  LController: IRadIAAgentRunController;
  LDecisionProvider: IRadIAAgentDecisionProvider;
  LEvent: TEvent;
  LExecutor: IRadIAToolExecutor;
  LFinishedAfterRelease: Boolean;
  LResult: TRadIAAgentRunResult;
  LService: IRadIAService;
  LStateJson: string;
  LStore: IRadIAAgentCheckpointStore;
begin
  LFinishedAfterRelease := False;
  LEvent := TEvent.Create(nil, True, False, '');
  try
    LService := TRadIAMockAgentService.Create(
      '{"kind":"complete","message":"Async objective completed."}'
    );
    LDecisionProvider := TRadIAAgentServiceDecisionProvider.Create(
      LService,
      [],
      TRadIAAgentProviderSettings.Default('[]')
    );
    LExecutor := TRadIAMockAgentToolExecutor.Create(
      TRadIAToolResult.Succeeded('{}')
    );
    LStore := TRadIAMemoryAgentCheckpointStore.Create;
    LController := TRadIAAgentRunController.Create(
      LExecutor,
      LDecisionProvider,
      LStore,
      procedure(const ASnapshotJson: string)
      begin
        LStateJson := ASnapshotJson;
      end,
      procedure(const ARunResult: TRadIAAgentRunResult)
      begin
        LFinishedAfterRelease := not LController.IsRunning;
        LResult := ARunResult;
        LEvent.SetEvent;
      end
    );

    LController.Start(
      'Complete asynchronously.',
      'async-session',
      'project',
      TRadIAAgentLimits.Default
    );

    Assert.AreEqual(wrSignaled, LEvent.WaitFor(5000));
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.IsTrue(LFinishedAfterRelease);
    Assert.AreEqual('Async objective completed.', LResult.Message);
    Assert.Contains(LStateJson, '"status":"completed"');
  finally
    LController := nil;
    LEvent.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestControllerCancellationUnblocksProviderWait;
var
  LController: IRadIAAgentRunController;
  LDecisionProvider: IRadIAAgentDecisionProvider;
  LEvent: TEvent;
  LExecutor: IRadIAToolExecutor;
  LResult: TRadIAAgentRunResult;
  LServiceObject: TRadIAMockAgentService;
  LService: IRadIAService;
  LStore: IRadIAAgentCheckpointStore;
  LWaitCount: Integer;
begin
  LEvent := TEvent.Create(nil, True, False, '');
  try
    LServiceObject := TRadIAMockAgentService.Create('__wait__');
    LService := LServiceObject;
    LDecisionProvider := TRadIAAgentServiceDecisionProvider.Create(
      LService,
      [],
      TRadIAAgentProviderSettings.Default('[]')
    );
    LExecutor := TRadIAMockAgentToolExecutor.Create(
      TRadIAToolResult.Succeeded('{}')
    );
    LStore := TRadIAMemoryAgentCheckpointStore.Create;
    LController := TRadIAAgentRunController.Create(
      LExecutor,
      LDecisionProvider,
      LStore,
      nil,
      procedure(const ARunResult: TRadIAAgentRunResult)
      begin
        LResult := ARunResult;
        LEvent.SetEvent;
      end
    );
    LController.Start(
      'Wait for cancellation.',
      'cancel-wait-session',
      'project',
      TRadIAAgentLimits.Default
    );
    LWaitCount := 0;
    while (LServiceObject.Prompt = '') and (LWaitCount < 100) do
    begin
      TThread.Sleep(10);
      Inc(LWaitCount);
    end;

    LController.Cancel;

    Assert.AreEqual(wrSignaled, LEvent.WaitFor(5000));
    Assert.AreEqual(asCancelled, LResult.Status);
    Assert.IsTrue(LServiceObject.Cancelled);
  finally
    LController := nil;
    LEvent.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestTokenBudgetStopsBeforePlanExecution;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LLogger: IRadIALogger;
  LLoggerObject: TRadIAMockAgentMetricsLogger;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
  LServiceObject: TRadIAMockAgentService;
  LService: IRadIAService;
  LStore: IRadIAAgentCheckpointStore;
  LUsage: TTokenUsage;
begin
  LLoggerObject := TRadIAMockAgentMetricsLogger.Create;
  LLogger := LLoggerObject;
  TLogger.SetActiveLogger(LLogger);
  try
  LServiceObject := TRadIAMockAgentService.Create(
    '{"kind":"plan","message":"Plan.",' +
    '"steps":[{"title":"Inspect"}]}'
  );
  LUsage := TTokenUsage.Empty;
  LUsage.PromptTokens := 4;
  LUsage.CompletionTokens := 2;
  LUsage.TotalTokens := 6;
  LServiceObject.Usage := LUsage;
  LService := LServiceObject;
  LProvider := TRadIAAgentServiceDecisionProvider.Create(
    LService,
    [],
    TRadIAAgentProviderSettings.Default('[]')
  );
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{}')
  );
  LExecutor := LExecutorObject;
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Respect token budget.',
      'token-budget-session',
      'project',
      TRadIAAgentLimits.Create(10, 3, 60000, 5)
    );

    Assert.AreEqual(asFailed, LResult.Status);
    Assert.Contains(LResult.Message, 'local run token budget');
    Assert.AreEqual(0, LExecutorObject.CallCount);
    Assert.Contains(LRuntime.SnapshotJson, '"totalTokens":6');
    AssertLastRunSummary(LLoggerObject, 'failed', 'tokenBudget');
  finally
    LRuntime.Free;
  end;
  finally
    TLogger.SetActiveLogger(TConcreteLogger.Create);
  end;
end;

procedure TTestRadIAAgentRuntime.TestZeroTokenBudgetAllowsUnlimitedRun;
var
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LResult: TRadIAAgentRunResult;
  LRuntime: TRadIAAgentRuntime;
  LServiceObject: TRadIAMockAgentService;
  LStore: IRadIAAgentCheckpointStore;
  LUsage: TTokenUsage;
begin
  LServiceObject := TRadIAMockAgentService.Create(
    '{"kind":"plan","message":"Plan ready.",' +
    '"steps":[{"title":"Inspect"}]}'
  );
  LUsage := TTokenUsage.Empty;
  LUsage.PromptTokens := 150000;
  LUsage.CompletionTokens := 50000;
  LUsage.TotalTokens := 200000;
  LServiceObject.Usage := LUsage;
  LProvider := TRadIAAgentServiceDecisionProvider.Create(
    LServiceObject,
    [],
    TRadIAAgentProviderSettings.Default('[]')
  );
  LExecutor := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{}')
  );
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Run without a local token budget.',
      'unlimited-token-session',
      'project',
      TRadIAAgentLimits.Create(10, 3, 60000, 0)
    );

    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    Assert.Contains(LRuntime.SnapshotJson, '"maxTotalTokens":0');
    Assert.Contains(LRuntime.SnapshotJson, '"totalTokens":200000');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestPauseAndResumeFromCheckpoint;
var
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LObserverObject: TRadIAPausingAgentObserver;
  LObserver: IRadIAAgentObserver;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LExecutor := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{"value":1}')
  );
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Approve pause plan.',
      '[{"title":"Read current state"}]'
    ),
    TRadIAAgentDecision.CallTool('ReadFile', '{}'),
    TRadIAAgentDecision.Complete('Resumed.')
  ]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LObserverObject := TRadIAPausingAgentObserver.Create;
  LObserver := LObserverObject;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore, LObserver);
  try
    LObserverObject.Runtime := LRuntime;
    LObserverObject.PauseOnToolStep := True;
    LResult := LRuntime.Start(
      'Pause and resume.',
      'pause-session',
      'project',
      TRadIAAgentLimits.Default
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);

    LResult := LRuntime.Resume('pause-session');
    Assert.AreEqual(asPaused, LResult.Status);
    Assert.AreEqual(1, LResult.StepCount);

    LResult := LRuntime.Resume('pause-session');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual(1, LResult.StepCount);
  finally
    LObserverObject.Runtime := nil;
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestReplayStepAppendsAuditedPausedResult;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LInvalidStateRejected: Boolean;
  LProvider: IRadIAAgentDecisionProvider;
  LResult: TRadIAAgentRunResult;
  LRuntime: TRadIAAgentRuntime;
  LSnapshot: string;
  LStoreObject: TRadIAMemoryAgentCheckpointStore;
  LStore: IRadIAAgentCheckpointStore;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{"value":"fresh"}')
  );
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([]);
  LStoreObject := TRadIAMemoryAgentCheckpointStore.Create;
  LStore := LStoreObject;
  LStore.Save(
    'replay-session',
    '{"schemaVersion":1,"sessionId":"replay-session",' +
    '"projectId":"project","objective":"Inspect","status":"paused",' +
    '"message":"Paused","planApproved":true,' +
    '"plan":[{"title":"Inspect"}],"maxSteps":20,' +
    '"maxRepeatedCalls":3,"maxDurationMilliseconds":900000,' +
    '"maxTotalTokens":100000,"maxEstimatedCostMicros":0,' +
    '"elapsedMilliseconds":10,"promptTokens":0,' +
    '"completionTokens":0,"estimatedCostMicros":0,' +
    '"steps":[{"index":1,"toolName":"ReadFile","arguments":"{}",' +
    '"correlationId":"original","success":true,"result":"{}",' +
    '"errorCode":"","errorMessage":"","mutation":false}]}'
  );
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.ReplayStep('replay-session', 1);

    Assert.AreEqual(asPaused, LResult.Status);
    Assert.AreEqual(2, LResult.StepCount);
    Assert.AreEqual(1, LExecutorObject.CallCount);
    Assert.IsTrue(LStoreObject.TryLoad('replay-session', LSnapshot));
    Assert.Contains(LSnapshot, '"replayOfStepIndex":1');
    Assert.Contains(LSnapshot, 'replayed successfully');
    LStore.Save(
      'replay-session',
      LSnapshot.Replace('"status":"paused"', '"status":"running"')
    );
    LInvalidStateRejected := False;
    try
      LRuntime.ReplayStep('replay-session', 1);
    except
      on EInvalidOp do
        LInvalidStateRejected := True;
    end;
    Assert.IsTrue(LInvalidStateRejected);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestProviderRepairsFormatOnceWithoutReplayingTools;
var
  LServiceObject: TRadIAMockAgentService;
  LService: IRadIAService;
  LProvider: IRadIAAgentDecisionProvider;
  LDecision: TRadIAAgentDecision;
begin
  LServiceObject := TRadIAMockAgentService.Create('{"kind":"complete","message":"Done"}}');
  LService := LServiceObject;
  LServiceObject.RepairResponse := '{"kind":"complete","message":"Done"}';
  LProvider := TRadIAAgentServiceDecisionProvider.Create(LService, [],
    TRadIAAgentProviderSettings.Default('[]'));
  LDecision := LProvider.NextDecision('{"objective":"Inspect","planApproved":true}');
  Assert.AreEqual(adComplete, LDecision.Kind);
  Assert.AreEqual(2, LServiceObject.RequestCount);
  Assert.Contains(LServiceObject.Prompt, 'FORMAT REPAIR');
  LServiceObject.RepairResponse := '';
  LServiceObject.FResponse := '{invalid}';
  LServiceObject.FRequestCount := 0;
  Assert.WillRaise(procedure begin
    LProvider.NextDecision('{"objective":"Inspect","planApproved":true}');
  end, EConvertError);
  Assert.AreEqual(2, LServiceObject.RequestCount);
end;

procedure TTestRadIAAgentRuntime.TestRealEditorToolsRemainAvailableWithPinnedSave;
var
  LServiceObject: TRadIAMockAgentService;
  LService: IRadIAService;
  LProvider: IRadIAAgentDecisionProvider;
begin
  LServiceObject := TRadIAMockAgentService.Create('{"kind":"complete","message":"Done"}');
  LService := LServiceObject;
  LProvider := TRadIAAgentServiceDecisionProvider.Create(LService, [],
    TRadIAAgentProviderSettings.Default(
      '[{"name":"GetEditorContent"},{"name":"NavigateToFile"},{"name":"SaveActiveFile"}]'));
  LProvider.NextDecision('{"objective":"Fix and build the unit","planApproved":true}');
  Assert.Contains(LServiceObject.Prompt, '"name":"GetEditorContent"');
  Assert.Contains(LServiceObject.Prompt, '"name":"NavigateToFile"');
  Assert.Contains(LServiceObject.Prompt, '"name":"SaveActiveFile"');
  LProvider.NextDecision('{"objective":"Edit in memory only","planApproved":true}');
  Assert.DoesNotContain(LServiceObject.Prompt, '"name":"SaveActiveFile"');
end;

procedure TTestRadIAAgentRuntime.TestEditorOnlyObjectiveRejectsSaveBeforeExecution(const AToolName: string);
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded('{}'));
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Edit.', '[{"title":"Edit"}]'),
    TRadIAAgentDecision.CallTool(AToolName, '{}')]);
  LRuntime := NewRuntime(LExecutor, LProvider, TRadIAMemoryAgentCheckpointStore.Create);
  try
    LRuntime.Start('Edit in memory only.', 'no-save', 'project', TRadIAAgentLimits.Default);
    Assert.AreEqual(asFailed, LRuntime.Resume('no-save').Status);
    Assert.AreEqual(0, LExecutorObject.CallCount);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestEquivalentKnowledgeQueriesDoNotRenewProgress(const AChangedRevision: Boolean);
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded('{}'));
  LExecutor := LExecutorObject;
  LExecutorObject.OnExecute := procedure
    var
      LRevision: string;
    begin
      LRevision := 'one';
      if AChangedRevision and (LExecutorObject.CallCount = 2) then
        LRevision := 'two';
      LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(Format(
        '{"query":"query%d","results":[{"fileName":"Unit.pas","revision":"%s",' +
        '"score":%d,"content":"Result := 42;"}]}',
        [LExecutorObject.CallCount, LRevision, LExecutorObject.CallCount]));
    end;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Inspect.', '[{"title":"Inspect"}]'),
    TRadIAAgentDecision.CallTool('SearchProjectKnowledge', '{"query":"Compute"}'),
    TRadIAAgentDecision.CallTool('SearchProjectKnowledge', '{"query":"Compute implementation"}'),
    TRadIAAgentDecision.Complete('Done.')]);
  LRuntime := NewRuntime(LExecutor, LProvider, TRadIAMemoryAgentCheckpointStore.Create);
  try
    LRuntime.Start('Inspect.', 'knowledge-progress', 'project', TRadIAAgentLimits.Create(1, 3));
    LResult := LRuntime.Resume('knowledge-progress');
    if AChangedRevision then
      Assert.AreEqual(asCompleted, LResult.Status)
    else
    begin
      Assert.AreEqual(asFailed, LResult.Status);
      Assert.Contains(LResult.Message, 'without new tool progress');
    end;
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestSaveInvalidatesReusableDiskReads;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded('{}'));
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Inspect.', '[{"title":"Inspect saved file"}]'),
    TRadIAAgentDecision.CallTool('ReadFile', '{"path":"Unit.pas"}'),
    TRadIAAgentDecision.CallTool('SaveActiveFile', '{}'),
    TRadIAAgentDecision.CallTool('ReadFile', '{"path":"Unit.pas"}'),
    TRadIAAgentDecision.Complete('Done.')]);
  LRuntime := NewRuntime(LExecutor, LProvider, TRadIAMemoryAgentCheckpointStore.Create);
  try
    LRuntime.Start('Inspect.', 'save-cache', 'project', TRadIAAgentLimits.Default);
    Assert.AreEqual(asCompleted, LRuntime.Resume('save-cache').Status);
    Assert.AreEqual(3, LExecutorObject.CallCount);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestDiskBuildWaitsForTaskPersistence(const AToolName: string);
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded('{}'));
  LExecutor := LExecutorObject;
  LExecutorObject.OnExecute := procedure
    begin
      case LExecutorObject.CallCount of
        1: LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
          '{"targetFile":"Unit.pas","proposedRevision":"changed"}');
        2: LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
          '{"fileName":"Unit.pas","saved":true,"revision":"changed"}');
        3: LExecutorObject.ToolResult := TRadIAToolResult.Succeeded('{"status":"succeeded"}');
      end;
    end;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Correct.', '[{"title":"Correct and build"}]'),
    TRadIAAgentDecision.CallTool(AToolName, '{"previewId":"reviewed"}'),
    TRadIAAgentDecision.CallTool('BuildProject', '{}'),
    TRadIAAgentDecision.CallTool('SaveActiveFile', '{"fileName":"Unit.pas","expectedRevision":"changed"}'),
    TRadIAAgentDecision.CallTool('BuildProject', '{}'),
    TRadIAAgentDecision.Complete('Validated.')]);
  LRuntime := NewRuntime(LExecutor, LProvider, TRadIAMemoryAgentCheckpointStore.Create);
  try
    LRuntime.Start('Correct and build.', 'persist-before-build', 'project', TRadIAAgentLimits.Default);
    Assert.AreEqual(asCompleted, LRuntime.Resume('persist-before-build').Status);
    Assert.AreEqual(3, LExecutorObject.CallCount);
    Assert.Contains(LRuntime.SnapshotJson, 'unsaved_task_buffers');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestBatchPartialSaveKeepsBuildBlocked;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded('{}'));
  LExecutor := LExecutorObject;
  LExecutorObject.OnExecute := procedure
    begin
      case LExecutorObject.CallCount of
        1: LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
          '{"targetFile":"First.pas","proposedRevision":"first"}');
        2: LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
          '{"targetFile":"Second.pas","proposedRevision":"second"}');
        3: LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
          '{"saved":false,"files":[{"fileName":"First.pas","saved":true},' +
          '{"fileName":"Second.pas","saved":false}]}');
        4: LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
          '{"saved":true,"files":[{"fileName":"Second.pas","saved":true}]}');
        5: LExecutorObject.ToolResult := TRadIAToolResult.Succeeded('{"status":"succeeded"}');
      end;
    end;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Correct both.', '[{"title":"Correct and build"}]'),
    TRadIAAgentDecision.CallTool('ApplyPatch', '{"previewId":"first"}'),
    TRadIAAgentDecision.CallTool('ApplyPatch', '{"previewId":"second"}'),
    TRadIAAgentDecision.CallTool('SaveTaskFiles', '{}'),
    TRadIAAgentDecision.CallTool('BuildProject', '{}'),
    TRadIAAgentDecision.CallTool('SaveTaskFiles', '{"retry":"Second.pas"}'),
    TRadIAAgentDecision.CallTool('BuildProject', '{}'),
    TRadIAAgentDecision.Complete('Validated both.')]);
  LRuntime := NewRuntime(LExecutor, LProvider, TRadIAMemoryAgentCheckpointStore.Create);
  try
    LRuntime.Start('Correct and build both units.', 'batch-persistence', 'project', TRadIAAgentLimits.Default);
    Assert.AreEqual(asCompleted, LRuntime.Resume('batch-persistence').Status);
    Assert.AreEqual(5, LExecutorObject.CallCount);
    Assert.Contains(LRuntime.SnapshotJson, 'unsaved_task_buffers');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestMultiFilePatchRequiresAllFilesSaved;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded('{}'));
  LExecutor := LExecutorObject;
  LExecutorObject.OnExecute := procedure
    begin
      case LExecutorObject.CallCount of
        1: LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
          '{"previewId":"group","state":"prepared","files":[]}');
        2: LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
          '{"previewId":"group","state":"applied","files":[' +
          '{"targetFile":"First.pas","proposedRevision":"first"},' +
          '{"targetFile":"Second.pas","proposedRevision":"second"}]}');
        3: LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
          '{"saved":true,"files":[{"fileName":"First.pas","saved":true},' +
          '{"fileName":"Second.pas","saved":true}]}');
        4: LExecutorObject.ToolResult := TRadIAToolResult.Succeeded('{"status":"succeeded"}');
      end;
    end;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Correct both.', '[{"title":"Correct and build"}]'),
    TRadIAAgentDecision.CallTool('PrepareMultiFilePatch', '{}'),
    TRadIAAgentDecision.CallTool('ApplyMultiFilePatch', '{"previewId":"group"}'),
    TRadIAAgentDecision.CallTool('BuildProject', '{}'),
    TRadIAAgentDecision.CallTool('SaveTaskFiles', '{}'),
    TRadIAAgentDecision.CallTool('BuildProject', '{}'),
    TRadIAAgentDecision.Complete('Validated both.')]);
  LRuntime := NewRuntime(LExecutor, LProvider, TRadIAMemoryAgentCheckpointStore.Create);
  try
    LRuntime.Start('Correct and build both units.', 'multi-file-persistence', 'project', TRadIAAgentLimits.Default);
    Assert.AreEqual(asCompleted, LRuntime.Resume('multi-file-persistence').Status);
    Assert.AreEqual(4, LExecutorObject.CallCount);
    Assert.Contains(LRuntime.SnapshotJson, 'unsaved_task_buffers');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestRevertedMultiFilePatchMustBeSavedBeforeBuild;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded('{}'));
  LExecutor := LExecutorObject;
  LExecutorObject.OnExecute := procedure
    begin
      case LExecutorObject.CallCount of
        1, 4: LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
          '{"previewId":"group","state":"reverted","files":[{"targetFile":"First.pas"}]}');
        2, 5: LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
          '{"saved":true,"files":[{"fileName":"First.pas","saved":true}]}');
        3, 6: LExecutorObject.ToolResult := TRadIAToolResult.Succeeded('{"status":"succeeded"}');
      end;
    end;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Edit and undo.', '[{"title":"Edit, save, undo and build"}]'),
    TRadIAAgentDecision.CallTool('ApplyMultiFilePatch', '{"previewId":"group"}'),
    TRadIAAgentDecision.CallTool('SaveTaskFiles', '{}'),
    TRadIAAgentDecision.CallTool('BuildProject', '{}'),
    TRadIAAgentDecision.CallTool('RevertMultiFilePatch', '{"previewId":"group"}'),
    TRadIAAgentDecision.CallTool('BuildProject', '{}'),
    TRadIAAgentDecision.CallTool('SaveTaskFiles', '{}'),
    TRadIAAgentDecision.CallTool('BuildProject', '{}'),
    TRadIAAgentDecision.Complete('Undo built successfully.')]);
  LRuntime := NewRuntime(LExecutor, LProvider, TRadIAMemoryAgentCheckpointStore.Create);
  try
    LRuntime.Start('Edit, save, undo and build.', 'revert-persistence', 'project', TRadIAAgentLimits.Default);
    Assert.AreEqual(asCompleted, LRuntime.Resume('revert-persistence').Status);
    Assert.AreEqual(6, LExecutorObject.CallCount);
    Assert.Contains(LRuntime.SnapshotJson, 'unsaved_task_buffers');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestDesignerMutationInvalidatesEarlierBuild(const AToolName: string);
var
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
begin
  LExecutor := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded('{"status":"succeeded"}'));
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Update.', '[{"title":"Update and build"}]'),
    TRadIAAgentDecision.CallTool('BuildProject', '{}'),
    TRadIAAgentDecision.CallTool(AToolName, '{}'),
    TRadIAAgentDecision.Complete('Done.'),
    TRadIAAgentDecision.Fail('A build after the Designer change is still required.')]);
  LRuntime := NewRuntime(LExecutor, LProvider, TRadIAMemoryAgentCheckpointStore.Create);
  try
    LRuntime.Start('Update the Designer and build.', 'designer-build', 'project', TRadIAAgentLimits.Default);
    Assert.AreEqual(asFailed, LRuntime.Resume('designer-build').Status);
    Assert.Contains(LRuntime.SnapshotJson, '"buildPassed":false');
    Assert.Contains(LRuntime.SnapshotJson, '"mutation":true');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestToolCompletionRequiresSuccessfulApplication(const ASuccess: Boolean);
var
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
  LToolResult: TRadIAToolResult;
begin
  if ASuccess then
    LToolResult := TRadIAToolResult.Succeeded('{}')
  else
    LToolResult := TRadIAToolResult.Failed('apply_failed', 'Application failed.');
  LExecutor := TRadIAMockAgentToolExecutor.Create(LToolResult);
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Edit.', '[{"title":"Apply the requested edit"}]'),
    TRadIAAgentDecision.CallToolWithCompletion('ApplyPatch', '{"previewId":"reviewed"}', 'Applied.'),
    TRadIAAgentDecision.Fail('Application failed.')]);
  LRuntime := NewRuntime(LExecutor, LProvider, TRadIAMemoryAgentCheckpointStore.Create);
  try
    LRuntime.Start('Edit in memory only.', 'tool-completion', 'project', TRadIAAgentLimits.Default);
    if ASuccess then
      Assert.AreEqual(asCompleted, LRuntime.Resume('tool-completion').Status)
    else
      Assert.AreEqual(asFailed, LRuntime.Resume('tool-completion').Status);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestToolCompletionCannotSkipRequiredBuild;
var
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
begin
  LExecutor := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded('{}'));
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Correct.', '[{"title":"Correct and build"}]'),
    TRadIAAgentDecision.CallToolWithCompletion('ApplyPatch', '{"previewId":"reviewed"}', 'Done.'),
    TRadIAAgentDecision.Fail('Build still required.')]);
  LRuntime := NewRuntime(LExecutor, LProvider, TRadIAMemoryAgentCheckpointStore.Create);
  try
    LRuntime.Start('Correct and build the unit.', 'required-build', 'project', TRadIAAgentLimits.Default);
    Assert.AreEqual(asFailed, LRuntime.Resume('required-build').Status);
    Assert.Contains(LRuntime.SnapshotJson, '"buildPassed":false');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestCompactionPreservesPinnedPersistenceMetadata;
var
  LRoot: string;
  LExecutor: IRadIAToolExecutor;
  LProviderObject: TRadIAMockAgentDecisionProvider;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
begin
  LRoot := TPath.Combine(TPath.GetTempPath, 'RadIA-CriticalMetadata-' + TGUID.NewGuid.ToString);
  LExecutor := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded(
    '{"targetFile":"Unit.pas","proposedRevision":"changed-revision","previewId":"reviewed",' +
    '"files":[{"fileName":"Other.pas","revision":"batch-revision","saved":false}],' +
    '"proposedContent":"' + StringOfChar('x', 50000) + '"}'));
  LProviderObject := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Edit.', '[{"title":"Edit"}]'),
    TRadIAAgentDecision.CallTool('ApplyPatch', '{"previewId":"reviewed"}'),
    TRadIAAgentDecision.Complete('Applied in memory.')]);
  LProvider := LProviderObject;
  LRuntime := TRadIAAgentRuntime.Create(LExecutor, LProvider,
    TRadIAMemoryAgentCheckpointStore.Create, nil, TRadIAResultCompactor.Create,
    TRadIAAgentFileResultStore.Create(LRoot));
  try
    LRuntime.Start('Edit in memory only.', 'critical-metadata', 'project', TRadIAAgentLimits.Default);
    Assert.AreEqual(asCompleted, LRuntime.Resume('critical-metadata').Status);
    Assert.Contains(LProviderObject.ContextJson, 'changed-revision');
    Assert.Contains(LProviderObject.ContextJson, 'batch-revision');
    Assert.Contains(LProviderObject.ContextJson, 'Other.pas');
    Assert.Contains(LProviderObject.ContextJson, 'Unit.pas');
    Assert.IsTrue(Length(LProviderObject.ContextJson) < 50000);
  finally
    LRuntime.Free;
    if TDirectory.Exists(LRoot) then
      TDirectory.Delete(LRoot, True);
  end;
end;

procedure TTestRadIAAgentRuntime.TestProviderBuildsDecisionFromService;
var
  LDecision: TRadIAAgentDecision;
  LHistory: TArray<IRadIAChatMessage>;
  LProvider: IRadIAAgentDecisionProvider;
  LServiceObject: TRadIAMockAgentService;
  LService: IRadIAService;
begin
  LServiceObject := TRadIAMockAgentService.Create(
    '{"kind":"tool","tool":"ReadFile","arguments":{"path":"unit.pas"}}'
  );
  LService := LServiceObject;
  SetLength(LHistory, 1);
  LHistory[0] := TRadIAChatMessage.CreateMessage(
    mrUser,
    'Earlier conversational detail that is not part of this objective.'
  );
  LProvider := TRadIAAgentServiceDecisionProvider.Create(
    LService,
    LHistory,
    TRadIAAgentProviderSettings.Default('[]')
  );

  LDecision := LProvider.NextDecision('{"objective":"Inspect"}');

  Assert.AreEqual(adToolCall, LDecision.Kind);
  Assert.AreEqual('ReadFile', LDecision.ToolName);
  Assert.Contains(LDecision.ArgumentsJson, '"path":"unit.pas"');
  Assert.Contains(LServiceObject.Prompt, 'CURRENT_STATE:');
  Assert.Contains(LServiceObject.Prompt, '{"objective":"Inspect"}');
  Assert.Contains(LServiceObject.Prompt, 'TOOLS:' + sLineBreak + '[]');
  Assert.Contains(LServiceObject.Prompt, '{"kind":"plan","steps":');
  Assert.Contains(LServiceObject.Prompt, 'initial tool catalog is intentionally empty');
  Assert.AreEqual(0, LServiceObject.HistoryMessageCount);
  Assert.Contains(
    LServiceObject.Prompt,
    'When GetToolResultRange returns hasMore=false'
  );
  Assert.Contains(
    LServiceObject.Prompt,
    'Cover the requested outcome, inspection, implementation, and validation'
  );
  Assert.DoesNotContain(
    LServiceObject.Prompt,
    'Do not list, navigate to, read, or audit generated template files'
  );
end;

procedure TTestRadIAAgentRuntime.TestProviderLimitsProjectCreationToolCatalog;
var
  LProvider: IRadIAAgentDecisionProvider;
  LService: IRadIAService;
  LServiceObject: TRadIAMockAgentService;
begin
  LServiceObject := TRadIAMockAgentService.Create(
    '{"kind":"complete","message":"Done."}'
  );
  LService := LServiceObject;
  LProvider := TRadIAAgentServiceDecisionProvider.Create(
    LService,
    [],
    TRadIAAgentProviderSettings.Default(
      '[{"name":"BuildProject"},{"name":"ReadFile"},' +
        '{"name":"CreateProjectFromTemplate"}]'
    )
  );

  LProvider.NextDecision(
    '{"objective":"Create a Delphi project from the user requirements.",' +
    '"planApproved":true}'
  );

  Assert.Contains(LServiceObject.Prompt, '"name":"BuildProject"');
  Assert.Contains(
    LServiceObject.Prompt,
    '"name":"CreateProjectFromTemplate"'
  );
  Assert.DoesNotContain(LServiceObject.Prompt, '"name":"ReadFile"');
  Assert.Contains(LServiceObject.Prompt, 'a successful BuildProject, complete immediately');
  Assert.DoesNotContain(LServiceObject.Prompt, 'Before the first tool call');
end;

procedure TTestRadIAAgentRuntime.
  TestDecisionPromptOmitsCatalogVersionAndApprovedPlanInstructions;
var
  LApprovedPrompt: string;
  LProvider: IRadIAAgentDecisionProvider;
  LService: IRadIAService;
  LServiceObject: TRadIAMockAgentService;
begin
  LServiceObject := TRadIAMockAgentService.Create(
    '{"kind":"complete","message":"Done."}'
  );
  LService := LServiceObject;
  LProvider := TRadIAAgentServiceDecisionProvider.Create(
    LService,
    [],
    TRadIAAgentProviderSettings.Default(
      '[{"name":"ReadFile","version":"1.0.0",' +
      '"description":"Read a source file.","risk":"readOnly",' +
      '"inputSchema":"{\"type\":\"object\",\"required\":[\"path\"]}"}]'
    )
  );

  LProvider.NextDecision('{"objective":"Inspect source","planApproved":true}');
  LApprovedPrompt := LServiceObject.Prompt;

  Assert.Contains(LApprovedPrompt, '"name":"ReadFile"');
  Assert.Contains(LApprovedPrompt, '"risk":"readOnly"');
  Assert.Contains(LApprovedPrompt, '"inputSchema":{"type":"object","required":["path"]}');
  Assert.DoesNotContain(LApprovedPrompt, '"version":"1.0.0"');
  Assert.DoesNotContain(LApprovedPrompt, 'Before the first tool call');
  Assert.DoesNotContain(LApprovedPrompt, 'PreviewProjectTemplate');
  Assert.Contains(LApprovedPrompt, 'Read-only objectives do not require BuildProject');
  Assert.Contains(LApprovedPrompt, 'it does not require building a read-only objective');
  Assert.Contains(LApprovedPrompt, 'For pure analysis, plan inspection and the answer');
  Assert.Contains(LApprovedPrompt, 'unless the user explicitly requests them');
  Assert.Contains(LApprovedPrompt, 'BuildProject returns current build diagnostics');

  LProvider.NextDecision('{"objective":"Inspect source","planApproved":false}');

  Assert.Contains(LServiceObject.Prompt, 'Before the first tool call');
  Assert.IsTrue(Length(LServiceObject.Prompt) > Length(LApprovedPrompt) + 200);
end;

procedure TTestRadIAAgentRuntime.TestDecisionMetricsReportUsageWithoutPrompt;
var
  LLogger: IRadIALogger;
  LLoggerObject: TRadIAMockAgentMetricsLogger;
  LProvider: IRadIAAgentDecisionProvider;
  LService: IRadIAService;
  LServiceObject: TRadIAMockAgentService;
  LUsage: TTokenUsage;
begin
  LLoggerObject := TRadIAMockAgentMetricsLogger.Create;
  LLogger := LLoggerObject;
  TLogger.SetActiveLogger(LLogger);
  try
    LServiceObject := TRadIAMockAgentService.Create(
      '{"kind":"complete","message":"Done."}'
    );
    LUsage := TTokenUsage.Empty;
    LUsage.PromptTokens := 12;
    LUsage.CompletionTokens := 3;
    LServiceObject.Usage := LUsage;
    LService := LServiceObject;
    LProvider := TRadIAAgentServiceDecisionProvider.Create(
      LService,
      [],
      TRadIAAgentProviderSettings.Default('[{"name":"ReadFile"}]')
    );

    LProvider.NextDecision(
      '{"sessionId":"safe-run","objective":"SECRET_OBJECTIVE","steps":[],' +
      '"plan":["SECRET_PLAN"],"evidenceMemory":[],"periodicSummary":"SECRET_SUMMARY"}'
    );

    Assert.AreEqual<Integer>(1, LLoggerObject.Entries.Count);
    Assert.Contains(LLoggerObject.Entries[0], '"event":"agentDecision"');
    Assert.Contains(LLoggerObject.Entries[0], '"promptTokens":12');
    Assert.Contains(LLoggerObject.Entries[0], '"completionTokens":3');
    Assert.Contains(LLoggerObject.Entries[0], '"catalogCharacters":');
    Assert.Contains(LLoggerObject.Entries[0], '"instructionEnvelopeCharacters":');
    Assert.Contains(LLoggerObject.Entries[0], '"formatRepair":false');
    Assert.Contains(LLoggerObject.Entries[0], '"planCharacters":15');
    Assert.Contains(LLoggerObject.Entries[0], '"recentStepsCharacters":2');
    Assert.Contains(LLoggerObject.Entries[0], '"evidenceCharacters":2');
    Assert.Contains(LLoggerObject.Entries[0], '"summaryCharacters":16');
    Assert.DoesNotContain(LLoggerObject.Entries[0], 'SECRET_PLAN');
    Assert.DoesNotContain(LLoggerObject.Entries[0], 'SECRET_SUMMARY');
    Assert.DoesNotContain(LLoggerObject.Entries[0], 'SECRET_OBJECTIVE');
    Assert.DoesNotContain(LLoggerObject.Entries[0], 'ReadFile');
    Assert.DoesNotContain(LLoggerObject.Entries[0], 'safe-run');
  finally
    TLogger.SetActiveLogger(TConcreteLogger.Create);
  end;
end;

procedure TTestRadIAAgentRuntime.TestToolMetricsExcludeArgumentsAndResults;
var
  LEntry: string;
  LExecutor: IRadIAToolExecutor;
  LLogger: IRadIALogger;
  LLoggerObject: TRadIAMockAgentMetricsLogger;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
  LStore: IRadIAAgentCheckpointStore;
  LToolMetric: string;
begin
  LLoggerObject := TRadIAMockAgentMetricsLogger.Create;
  LLogger := LLoggerObject;
  TLogger.SetActiveLogger(LLogger);
  try
    LExecutor := TRadIAMockAgentToolExecutor.Create(
      TRadIAToolResult.Succeeded('{"content":"SECRET_RESULT"}')
    );
    LProvider := TRadIAMockAgentDecisionProvider.Create([
      TRadIAAgentDecision.Plan('Inspect.', '[{"title":"Inspect"}]'),
      TRadIAAgentDecision.CallTool('ReadFile', '{"secret":"SECRET_ARGUMENT"}'),
      TRadIAAgentDecision.Complete('Done.')
    ]);
    LStore := TRadIAMemoryAgentCheckpointStore.Create;
    LRuntime := NewRuntime(LExecutor, LProvider, LStore);
    try
      LRuntime.Start('Inspect.', 'safe-tool-run', 'project', TRadIAAgentLimits.Default);
      LRuntime.Resume('safe-tool-run');
      LToolMetric := '';
      for LEntry in LLoggerObject.Entries do
        if Pos('"event":"agentToolStep"', LEntry) > 0 then
          LToolMetric := LEntry;
      Assert.IsNotEmpty(LToolMetric);
      Assert.Contains(LToolMetric, '"toolName":"ReadFile"');
      Assert.Contains(LToolMetric, '"resultCharacters":');
      Assert.DoesNotContain(LToolMetric, 'SECRET_ARGUMENT');
      Assert.DoesNotContain(LToolMetric, 'SECRET_RESULT');
      Assert.DoesNotContain(LToolMetric, 'safe-tool-run');
    finally
      LRuntime.Free;
    end;
  finally
    TLogger.SetActiveLogger(TConcreteLogger.Create);
  end;
end;

procedure TTestRadIAAgentRuntime.
  TestRunSummaryExplainsOutcomeWithoutSensitiveContent;
var
  LEntry: string;
  LExecutor: IRadIAToolExecutor;
  LLogger: IRadIALogger;
  LLoggerObject: TRadIAMockAgentMetricsLogger;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
  LStore: IRadIAAgentCheckpointStore;
  LApprovalSummary: string;
  LSummary: string;
begin
  LLoggerObject := TRadIAMockAgentMetricsLogger.Create;
  LLogger := LLoggerObject;
  TLogger.SetActiveLogger(LLogger);
  try
    LExecutor := TRadIAMockAgentToolExecutor.Create(
      TRadIAToolResult.Failed('expected_failure', 'SECRET_RESULT')
    );
    LProvider := TRadIAMockAgentDecisionProvider.Create([
      TRadIAAgentDecision.Plan('Inspect.', '[{"title":"Inspect"}]'),
      TRadIAAgentDecision.CallTool(
        'ReadFile',
        '{"path":"SECRET_ARGUMENT"}'
      ),
      TRadIAAgentDecision.Complete('Done.')
    ]);
    LStore := TRadIAMemoryAgentCheckpointStore.Create;
    LRuntime := NewRuntime(LExecutor, LProvider, LStore);
    try
      LRuntime.Start(
        'SECRET_OBJECTIVE',
        'secret-session-id',
        'secret-project-id',
        TRadIAAgentLimits.Default
      );
      LRuntime.Resume('secret-session-id');

      LApprovalSummary := '';
      LSummary := '';
      for LEntry in LLoggerObject.Entries do
        if Pos('"event":"agentRunSummary"', LEntry) > 0 then
        begin
          if Pos('"status":"awaitingApproval"', LEntry) > 0 then
            LApprovalSummary := LEntry
          else if Pos('"status":"completed"', LEntry) > 0 then
            LSummary := LEntry;
        end;

      Assert.IsNotEmpty(LApprovalSummary);
      Assert.Contains(LApprovalSummary, '"stopReason":"awaitingApproval"');
      Assert.IsNotEmpty(LSummary);
      Assert.Contains(LSummary, '"status":"completed"');
      Assert.Contains(LSummary, '"stopReason":"completed"');
      Assert.Contains(LSummary, '"decisionCount":2');
      Assert.Contains(LSummary, '"firstDecisionDurationMilliseconds":');
      Assert.Contains(LSummary, '"toolCallCount":1');
      Assert.Contains(LSummary, '"toolFailureCount":1');
      Assert.Contains(LSummary, '"usageStatus":"unknown"');
      Assert.DoesNotContain(LSummary, 'SECRET_OBJECTIVE');
      Assert.DoesNotContain(LSummary, 'SECRET_ARGUMENT');
      Assert.DoesNotContain(LSummary, 'SECRET_RESULT');
      Assert.DoesNotContain(LSummary, 'secret-session-id');
      Assert.DoesNotContain(LSummary, 'secret-project-id');
    finally
      LRuntime.Free;
    end;
  finally
    TLogger.SetActiveLogger(TConcreteLogger.Create);
  end;
end;

procedure TTestRadIAAgentRuntime.
  TestRunSummaryClassifiesIncompleteDecisionMatrix;
var
  LExecutor: IRadIAToolExecutor;
  LLogger: IRadIALogger;
  LLoggerObject: TRadIAMockAgentMetricsLogger;
  LProvider: IRadIAAgentDecisionProvider;
  LResult: TRadIAAgentRunResult;
  LRuntime: TRadIAAgentRuntime;
  LStore: IRadIAAgentCheckpointStore;
begin
  LLoggerObject := TRadIAMockAgentMetricsLogger.Create;
  LLogger := LLoggerObject;
  TLogger.SetActiveLogger(LLogger);
  try
    LExecutor := TRadIAMockAgentToolExecutor.Create(
      TRadIAToolResult.Succeeded('{}')
    );

    LProvider := TRadIAMockAgentDecisionProvider.Create([]);
    LStore := TRadIAMemoryAgentCheckpointStore.Create;
    LRuntime := NewRuntime(LExecutor, LProvider, LStore);
    try
      LResult := LRuntime.Start(
        'Missing decision.',
        'missing-decision-session',
        'project',
        TRadIAAgentLimits.Default
      );
      Assert.AreEqual(asFailed, LResult.Status);
      AssertLastRunSummary(
        LLoggerObject,
        'failed',
        'agentReportedFailure'
      );
    finally
      LRuntime.Free;
    end;

    LProvider := TRadIAMockAgentDecisionProvider.Create([
      TRadIAAgentDecision.Plan('Invalid.', 'not-json')
    ]);
    LStore := TRadIAMemoryAgentCheckpointStore.Create;
    LRuntime := NewRuntime(LExecutor, LProvider, LStore);
    try
      LResult := LRuntime.Start(
        'Invalid plan.',
        'invalid-plan-session',
        'project',
        TRadIAAgentLimits.Default
      );
      Assert.AreEqual(asFailed, LResult.Status);
      AssertLastRunSummary(LLoggerObject, 'failed', 'planFailure');
    finally
      LRuntime.Free;
    end;

    LProvider := TRadIAMockAgentDecisionProvider.Create([
      TRadIAAgentDecision.Plan('Empty tool.', '[{"title":"Inspect"}]'),
      TRadIAAgentDecision.CallTool('', '{}')
    ]);
    LStore := TRadIAMemoryAgentCheckpointStore.Create;
    LRuntime := NewRuntime(LExecutor, LProvider, LStore);
    try
      LResult := LRuntime.Start(
        'Empty tool.',
        'empty-tool-session',
        'project',
        TRadIAAgentLimits.Default
      );
      Assert.AreEqual(asAwaitingApproval, LResult.Status);
      LResult := LRuntime.Resume('empty-tool-session');
      Assert.AreEqual(asFailed, LResult.Status);
      AssertLastRunSummary(LLoggerObject, 'failed', 'emptyToolName');
    finally
      LRuntime.Free;
    end;

    LProvider := TRadIAMockAgentDecisionProvider.Create([
      TRadIAAgentDecision.Plan('Partial.', '[{"title":"Inspect"}]'),
      TRadIAAgentDecision.CallTool('ReadFile', '{}')
    ]);
    LStore := TRadIAMemoryAgentCheckpointStore.Create;
    LRuntime := NewRuntime(LExecutor, LProvider, LStore);
    try
      LRuntime.Start(
        'Partial execution.',
        'partial-decision-session',
        'project',
        TRadIAAgentLimits.Default
      );
      LResult := LRuntime.Resume('partial-decision-session');
      Assert.AreEqual(asFailed, LResult.Status);
      AssertLastRunSummary(
        LLoggerObject,
        'failed',
        'agentReportedFailure'
      );
    finally
      LRuntime.Free;
    end;
  finally
    TLogger.SetActiveLogger(TConcreteLogger.Create);
  end;
end;

procedure TTestRadIAAgentRuntime.TestProviderParsesFencedCompletion;
var
  LDecision: TRadIAAgentDecision;
begin
  LDecision := TRadIAAgentServiceDecisionProvider.ParseDecision(
    '```json' + sLineBreak +
    '{"kind":"complete","message":"Finished safely."}' + sLineBreak +
    '```'
  );

  Assert.AreEqual(adComplete, LDecision.Kind);
  Assert.AreEqual('Finished safely.', LDecision.Message);
end;

procedure TTestRadIAAgentRuntime.TestProviderParsesPlan;
var
  LDecision: TRadIAAgentDecision;
begin
  LDecision := TRadIAAgentServiceDecisionProvider.ParseDecision(
    '{"kind":"plan","message":"Review first.",' +
    '"steps":[{"title":"Inspect","description":"Read project state"}]}'
  );

  Assert.AreEqual(adPlan, LDecision.Kind);
  Assert.AreEqual('Review first.', LDecision.Message);
  Assert.Contains(LDecision.PlanJson, '"title":"Inspect"');
end;

procedure TTestRadIAAgentRuntime.TestProviderParsesToolDecision;
var
  LDecision: TRadIAAgentDecision;
begin
  LDecision := TRadIAAgentServiceDecisionProvider.ParseDecision(
    '{"kind":"tool","tool":"BuildProject","arguments":{"wait":true}}'
  );

  Assert.AreEqual(adToolCall, LDecision.Kind);
  Assert.AreEqual('BuildProject', LDecision.ToolName);
  Assert.AreEqual('{"wait":true}', LDecision.ArgumentsJson);
end;

procedure TTestRadIAAgentRuntime.TestProviderRejectsInvalidDecision;
var
  LRaised: Boolean;
begin
  LRaised := False;
  try
    TRadIAAgentServiceDecisionProvider.ParseDecision(
      '{"kind":"unknown"}'
    );
  except
    on EConvertError do
      LRaised := True;
  end;
  Assert.IsTrue(LRaised);
end;

procedure TTestRadIAAgentRuntime.TestContinuesAfterSuccessfulStepWindow;
var
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LExecutor := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{}')
  );
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Approve limited plan.',
      '[{"title":"Run first tool"},{"title":"Run second tool"}]'
    ),
    TRadIAAgentDecision.CallTool('GetEditorContent', '{"step":1}'),
    TRadIAAgentDecision.CallTool('ReadFile', '{"path":"Unit1.pas"}'),
    TRadIAAgentDecision.Complete('Finished successfully.')
  ]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Respect the limit.',
      'limit-session',
      'project',
      TRadIAAgentLimits.Create(1, 3)
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('limit-session');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual(2, LResult.StepCount);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestStatusPollingDoesNotExtendProgressWindow;
var
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LExecutor := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded('{}'));
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Inspect.', '[{"title":"Inspect"}]'),
    TRadIAAgentDecision.CallTool('GetIDEState', '{}'),
    TRadIAAgentDecision.Complete('Premature.')]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LRuntime.Start('Inspect.', 'status-poll', 'project', TRadIAAgentLimits.Create(1, 3));
    LResult := LRuntime.Resume('status-poll');
    Assert.AreEqual(asFailed, LResult.Status);
    Assert.Contains(LResult.Message, 'without new tool progress');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestStopsAfterStepWindowWithoutProgress;
var
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LExecutor := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Failed('unavailable', 'The tool is unavailable.')
  );
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Approve bounded plan.',
      '[{"title":"Try available tools"}]'
    ),
    TRadIAAgentDecision.CallTool('GetEditorContent', '{"step":1}'),
    TRadIAAgentDecision.CallTool('GetEditorContent', '{"step":2}'),
    TRadIAAgentDecision.CallTool('GetEditorContent', '{"step":3}')
  ]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Stop when no tool succeeds.',
      'no-progress-session',
      'project',
      TRadIAAgentLimits.Create(2, 3)
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('no-progress-session');
    Assert.AreEqual(asFailed, LResult.Status);
    Assert.AreEqual(2, LResult.StepCount);
    Assert.Contains(LResult.Message, 'without new tool progress');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestCompletesBeyondStepWindowWithoutTokenBudget;
var
  LDecisions: TArray<TRadIAAgentDecision>;
  LExecutor: IRadIAToolExecutor;
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LIndex: Integer;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  SetLength(LDecisions, 27);
  LDecisions[0] := TRadIAAgentDecision.Plan(
    'Approve a longer plan.',
    '[{"title":"Read project context"}]'
  );
  for LIndex := 1 to 25 do
    LDecisions[LIndex] := TRadIAAgentDecision.CallTool(
      'GetEditorContent',
      Format('{"step":%d}', [LIndex])
    );
  LDecisions[26] := TRadIAAgentDecision.Complete('Finished.');
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{}')
  );
  LExecutorObject.OnExecute :=
    procedure
    begin
      LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
        Format('{"revision":%d}', [LExecutorObject.CallCount])
      );
    end;
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create(LDecisions);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Complete a long read-only task.',
      'long-progress-session',
      'project',
      TRadIAAgentLimits.Create(20, 3, 60000, 0)
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('long-progress-session');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual(25, LResult.StepCount);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestStopsRepeatedSuccessfulResultsAtSecondWindow;
var
  LDecisions: TArray<TRadIAAgentDecision>;
  LExecutor: IRadIAToolExecutor;
  LIndex: Integer;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  SetLength(LDecisions, 47);
  LDecisions[0] := TRadIAAgentDecision.Plan(
    'Approve bounded reads.',
    '[{"title":"Read project context"}]'
  );
  for LIndex := 1 to 45 do
    LDecisions[LIndex] := TRadIAAgentDecision.CallTool(
      'GetEditorContent',
      Format('{"step":%d}', [LIndex])
    );
  LDecisions[46] := TRadIAAgentDecision.Complete('Done.');
  LExecutor := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{"content":"unchanged"}')
  );
  LProvider := TRadIAMockAgentDecisionProvider.Create(LDecisions);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Avoid repeating unchanged reads.',
      'repeated-results-session',
      'project',
      TRadIAAgentLimits.Create(20, 3, 60000, 0)
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('repeated-results-session');
    Assert.AreEqual(asFailed, LResult.Status);
    Assert.AreEqual(40, LResult.StepCount);
    Assert.Contains(LResult.Message, 'without new tool progress');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestResumesCheckpointAtProgressWindowBoundary;
var
  LDecisions: TArray<TRadIAAgentDecision>;
  LExecutor: IRadIAToolExecutor;
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LIndex: Integer;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  SetLength(LDecisions, 27);
  LDecisions[0] := TRadIAAgentDecision.Plan(
    'Approve a resumable plan.',
    '[{"title":"Read project context"}]'
  );
  for LIndex := 1 to 25 do
    LDecisions[LIndex] := TRadIAAgentDecision.CallTool(
      'GetEditorContent',
      Format('{"step":%d}', [LIndex])
    );
  LDecisions[26] := TRadIAAgentDecision.Complete('Done.');
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{}')
  );
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create(LDecisions);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LExecutorObject.OnExecute :=
      procedure
      begin
        LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
          Format('{"revision":%d}', [LExecutorObject.CallCount])
        );
        if LExecutorObject.CallCount = 20 then
          LRuntime.RequestPause;
      end;
    LResult := LRuntime.Start(
      'Resume after a progress window.',
      'window-resume-session',
      'project',
      TRadIAAgentLimits.Create(20, 3, 60000, 0)
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('window-resume-session');
    Assert.AreEqual(asPaused, LResult.Status);
    Assert.AreEqual(20, LResult.StepCount);
    LResult := LRuntime.Resume('window-resume-session');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual(25, LResult.StepCount);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestRepeatedBuildsDoNotRenewProgressWindow;
var
  LDecisions: TArray<TRadIAAgentDecision>;
  LExecutor: IRadIAToolExecutor;
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LIndex: Integer;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  SetLength(LDecisions, 47);
  LDecisions[0] := TRadIAAgentDecision.Plan(
    'Approve bounded validation.',
    '[{"title":"Build the project"}]'
  );
  for LIndex := 1 to 45 do
    LDecisions[LIndex] := TRadIAAgentDecision.CallTool(
      'BuildProject',
      Format('{"attempt":%d}', [LIndex])
    );
  LDecisions[46] := TRadIAAgentDecision.Complete('Done.');
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{}')
  );
  LExecutorObject.OnExecute :=
    procedure
    var
      LMessages: string;
    begin
      LMessages := '[]';
      if Odd(LExecutorObject.CallCount) then
        LMessages := '[{"text":"Build output"}]';
      LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
        Format(
          '{"success":true,"status":"succeeded",' +
          '"projectFile":"Project.dproj","configuration":"Debug",' +
          '"platform":"Win32","durationMs":%d,"messages":%s}',
          [LExecutorObject.CallCount, LMessages]
        )
      );
    end;
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create(LDecisions);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Avoid repeating the same successful build.',
      'repeated-build-session',
      'Project.dproj',
      TRadIAAgentLimits.Create(20, 3, 60000, 0)
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('repeated-build-session');
    Assert.AreEqual(asFailed, LResult.Status);
    Assert.AreEqual(40, LResult.StepCount);
    Assert.Contains(LResult.Message, 'without new tool progress');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestDistinctSuccessfulMutationsRenewProgressWindow;
var
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LExecutor := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{"applied":true}')
  );
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Approve two independent changes.',
      '[{"title":"Edit two files"}]'
    ),
    TRadIAAgentDecision.CallTool('ApplyPatch', '{"path":"First.pas"}'),
    TRadIAAgentDecision.CallTool('ApplyPatch', '{"path":"Second.pas"}'),
    TRadIAAgentDecision.Fail('Stop after the second change.')
  ]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Apply distinct changes.',
      'distinct-mutation-session',
      'project',
      TRadIAAgentLimits.Create(1, 3)
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('distinct-mutation-session');
    Assert.AreEqual(asFailed, LResult.Status);
    Assert.AreEqual(2, LResult.StepCount);
    Assert.Contains(LResult.Message, 'Stop after the second change.');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestStopsRepeatedToolCalls;
var
  LExecutor: IRadIAToolExecutor;
  LLogger: IRadIALogger;
  LLoggerObject: TRadIAMockAgentMetricsLogger;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LLoggerObject := TRadIAMockAgentMetricsLogger.Create;
  LLogger := LLoggerObject;
  TLogger.SetActiveLogger(LLogger);
  try
  LExecutor := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{}')
  );
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Approve repeated calls.',
      '[{"title":"Read twice"}]'
    ),
    TRadIAAgentDecision.CallTool('ReadFile', '{}'),
    TRadIAAgentDecision.CallTool('ReadFile', '{}')
  ]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Detect a loop.',
      'repeat-session',
      'project',
      TRadIAAgentLimits.Create(10, 1)
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('repeat-session');
    Assert.AreEqual(asFailed, LResult.Status);
    Assert.AreEqual(1, LResult.StepCount);
    Assert.Contains(LResult.Message, 'repeated too many times');
    AssertLastRunSummary(LLoggerObject, 'failed', 'repeatedToolCall');
  finally
    LRuntime.Free;
  end;
  finally
    TLogger.SetActiveLogger(TConcreteLogger.Create);
  end;
end;

procedure TTestRadIAAgentRuntime.TestReusesSuccessfulRepeatedToolCall;
var
  LExecutor: IRadIAToolExecutor;
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LLogger: IRadIALogger;
  LLoggerObject: TRadIAMockAgentMetricsLogger;
  LProvider: IRadIAAgentDecisionProvider;
  LResult: TRadIAAgentRunResult;
  LRuntime: TRadIAAgentRuntime;
  LStore: IRadIAAgentCheckpointStore;
  LSummary: string;
begin
  LLoggerObject := TRadIAMockAgentMetricsLogger.Create;
  LLogger := LLoggerObject;
  TLogger.SetActiveLogger(LLogger);
  try
    LExecutorObject := TRadIAMockAgentToolExecutor.Create(
      TRadIAToolResult.Succeeded('{"content":"stable"}')
    );
    LExecutor := LExecutorObject;
    LProvider := TRadIAMockAgentDecisionProvider.Create([
      TRadIAAgentDecision.Plan(
        'Approve reuse.',
        '[{"title":"Inspect once"}]'
      ),
      TRadIAAgentDecision.CallTool('ReadFile', '{"path":"Sample.pas"}'),
      TRadIAAgentDecision.CallTool('ReadFile', '{"path":"Sample.pas"}'),
      TRadIAAgentDecision.Complete('Done.')
    ]);
    LStore := TRadIAMemoryAgentCheckpointStore.Create;
    LRuntime := NewRuntime(LExecutor, LProvider, LStore);
    try
      LRuntime.Start(
        'Reuse successful evidence.',
        'reuse-success-session',
        'project',
        TRadIAAgentLimits.Default
      );
      LResult := LRuntime.Resume('reuse-success-session');

      Assert.AreEqual(asCompleted, LResult.Status);
      Assert.AreEqual(1, LExecutorObject.CallCount);
      Assert.AreEqual(2, LResult.StepCount);
      LSummary := LLoggerObject.LastRunSummary;
      Assert.Contains(LSummary, '"decisionCount":3');
      Assert.Contains(LSummary, '"toolCallCount":1');
      Assert.Contains(LSummary, '"suppressedToolCallCount":1');
      Assert.Contains(LSummary, '"toolFailureCount":0');
      Assert.Contains(LSummary, '"repeatedDecisionCount":1');
      Assert.Contains(LSummary, '"recoveredRepeatCount":1');
    finally
      LRuntime.Free;
    end;
  finally
    TLogger.SetActiveLogger(TConcreteLogger.Create);
  end;
end;

procedure TTestRadIAAgentRuntime.TestRecoversDuplicateCompletedArtifactRange;
var
  LExecutor: IRadIAToolExecutor;
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LResultDirectory: string;
  LResultStore: IRadIAAgentResultStore;
  LStore: IRadIAAgentCheckpointStore;
  LStoreObject: TRadIAMemoryAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LResultDirectory := TPath.Combine(
    TPath.GetTempPath,
    'RadIA-ArtifactRecoveryResult-' + TGUID.NewGuid.ToString
  );
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded(
      '{"content":"same range","returnedCharacters":10,' +
      '"totalCharacters":10,"hasMore":false}'
    )
  );
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Review artifact recovery.',
      '[{"title":"Recover one artifact range"}]'
    ),
    TRadIAAgentDecision.CallTool(
      'GetToolResultRange',
      '{"artifactId":"artifact-1","offset":0,"length":100}'
    ),
    TRadIAAgentDecision.CallTool(
      'GetToolResultRange',
      '{"artifactId":"artifact-1","offset":0,"length":100}'
    ),
    TRadIAAgentDecision.Complete('Artifact reviewed.')
  ]);
  LStoreObject := TRadIAMemoryAgentCheckpointStore.Create;
  LStore := LStoreObject;
  LResultStore := TRadIAAgentFileResultStore.Create(LResultDirectory);
  LRuntime := TRadIAAgentRuntime.Create(
    LExecutor,
    LProvider,
    LStore,
    nil,
    TRadIAResultCompactor.Create,
    LResultStore
  );
  try
    LResult := LRuntime.Start(
      'Recover one artifact range.',
      'duplicate-artifact-range-session',
      'project',
      TRadIAAgentLimits.Default
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('duplicate-artifact-range-session');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual(2, LResult.StepCount);
    Assert.AreEqual(1, LExecutorObject.CallCount);
    Assert.Contains(
      LStoreObject.SnapshotJson,
      'artifact_range_already_complete'
    );
    Assert.DoesNotContain(
      LStoreObject.SnapshotJson,
      '"resultArtifactId"'
    );
  finally
    LRuntime.Free;
    if TDirectory.Exists(LResultDirectory) then
      TDirectory.Delete(LResultDirectory, True);
  end;
end;

procedure TTestRadIAAgentRuntime.
  TestReportsDestinationRecoveryAfterExistingDirectory;
var
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
  LStore: IRadIAAgentCheckpointStore;
begin
  LExecutor := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Failed(
      'tool_execution_failed',
      'Project destination folder must be empty.'
    )
  );
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Create the requested project.',
      '[{"title":"Create project"}]'
    ),
    TRadIAAgentDecision.CallTool('CreateProjectFromTemplate', '{}'),
    TRadIAAgentDecision.Fail('Choose another destination.')
  ]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Create a calculator with operation history.',
      'destination-recovery-session',
      '',
      TRadIAAgentLimits.Default
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('destination-recovery-session');
    Assert.AreEqual(asFailed, LResult.Status);
    Assert.AreEqual('destination', LResult.RecoveryInput);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestToolCallThenComplete;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStoreObject: TRadIAMemoryAgentCheckpointStore;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{"text":"content"}')
  );
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Approve read plan.',
      '[{"title":"Read unit"}]'
    ),
    TRadIAAgentDecision.CallTool('ReadFile', '{"path":"unit.pas"}'),
    TRadIAAgentDecision.Complete('Objective completed.')
  ]);
  LStoreObject := TRadIAMemoryAgentCheckpointStore.Create;
  LStore := LStoreObject;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Read the unit.',
      'complete-session',
      'project',
      TRadIAAgentLimits.Default
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    Assert.AreEqual(0, LExecutorObject.CallCount);
    LResult := LRuntime.Resume('complete-session');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual('Objective completed.', LResult.Message);
    Assert.AreEqual(1, LExecutorObject.CallCount);
    Assert.Contains(LStoreObject.SnapshotJson, '"status":"completed"');
    Assert.Contains(
      LStoreObject.SnapshotJson,
      '"startedElapsedMilliseconds":'
    );
    Assert.Contains(LStoreObject.SnapshotJson, '"durationMilliseconds":');
    Assert.Contains(LStoreObject.SnapshotJson, '"mutation":false');
    Assert.Contains(LStoreObject.SnapshotJson, '"risk":"readOnly"');
    Assert.Contains(LStoreObject.SnapshotJson, '"affectedFiles":[]');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestEquivalentReadArgumentsReuseEarlierEvidence;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{"content":"stable"}'));
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Inspect.', '[{"title":"Inspect"}]'),
    TRadIAAgentDecision.CallTool('ReadFile', '{"path":"Unit1.pas","start":1}'),
    TRadIAAgentDecision.CallTool('GetIDEState', '{}'),
    TRadIAAgentDecision.CallTool('ReadFile', '{"start":1, "path":"Unit1.pas"}'),
    TRadIAAgentDecision.Complete('Done.')]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LRuntime.Start('Inspect.', 'equivalent-read', 'project', TRadIAAgentLimits.Default);
    LResult := LRuntime.Resume('equivalent-read');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual(2, LExecutorObject.CallCount);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestEditorOnlyObjectiveCompletesWithoutBuild;
var
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  Assert.IsTrue(TRadIAAgentExecutionContract.ForObjective('Correct and build the unit.').RequireBuild);
  Assert.IsFalse(TRadIAAgentExecutionContract.ForObjective('Edit in memory only.').RequireBuild);
  LExecutor := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded('{}'));
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Edit.', '[{"title":"Edit in memory"}]'),
    TRadIAAgentDecision.CallTool('ApplyPatch', '{"previewId":"reviewed"}'),
    TRadIAAgentDecision.Complete('Applied in memory.')]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LRuntime.Start('Altere a rotina; não grave em disco ainda.', 'editor-only', 'project',
      TRadIAAgentLimits.Default);
    LResult := LRuntime.Resume('editor-only');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.Contains(LRuntime.SnapshotJson, '"requireBuild":false');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestCompletionRejectionsResetAfterNewProgress;
var
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LExecutor := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{"status":"succeeded"}'));
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Correct.', '[{"title":"Correct and build"}]'),
    TRadIAAgentDecision.CallTool('ApplyPatch', '{"previewId":"one"}'),
    TRadIAAgentDecision.Complete('Not yet.'),
    TRadIAAgentDecision.CallTool('ApplyPatch', '{"previewId":"two"}'),
    TRadIAAgentDecision.Complete('Not yet.'),
    TRadIAAgentDecision.CallTool('ApplyPatch', '{"previewId":"three"}'),
    TRadIAAgentDecision.Complete('Not yet.'),
    TRadIAAgentDecision.CallTool('BuildProject', '{}'),
    TRadIAAgentDecision.Complete('Validated.')]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LRuntime.Start('Correct.', 'completion-progress', 'project', TRadIAAgentLimits.Default);
    LResult := LRuntime.Resume('completion-progress');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual('Validated.', LResult.Message);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestMutationInvalidatesReusableRead(const AToolName: string);
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{"content":"changed"}'));
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Update.', '[{"title":"Update"}]'),
    TRadIAAgentDecision.CallTool('ReadFile', '{"path":"Unit1.pas"}'),
    TRadIAAgentDecision.CallTool(AToolName, '{"previewId":"reviewed"}'),
    TRadIAAgentDecision.CallTool('ReadFile', '{"path":"Unit1.pas"}'),
    TRadIAAgentDecision.Complete('Updated.')]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LRuntime.Start('Update.', 'read-after-write', 'project', TRadIAAgentLimits.Default,
      TRadIAAgentExecutionContract.Create(32, 20, 5, False, False, 'Update in memory.'));
    LResult := LRuntime.Resume('read-after-write');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual(3, LExecutorObject.CallCount);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestMultiplePreparedPatchesMustAllBeApplied;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{"previewId":"first"}'));
  LExecutorObject.OnExecute :=
    procedure
    begin
      if LExecutorObject.CallCount = 2 then
        LExecutorObject.ToolResult := TRadIAToolResult.Succeeded('{"previewId":"second"}');
    end;
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Apply both.', '[{"title":"Apply both"}]'),
    TRadIAAgentDecision.CallTool('PreparePatch', '{"targetFile":"A.pas"}'),
    TRadIAAgentDecision.CallTool('PreparePatch', '{"targetFile":"B.pas"}'),
    TRadIAAgentDecision.CallTool('ApplyPatch', '{"previewId":"second"}'),
    TRadIAAgentDecision.Complete('Premature.'),
    TRadIAAgentDecision.CallTool('ApplyPatch', '{"previewId":"first"}'),
    TRadIAAgentDecision.Complete('Both applied.')]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LRuntime.Start('Apply both.', 'multiple-preview', 'project', TRadIAAgentLimits.Default,
      TRadIAAgentExecutionContract.Create(32, 20, 5, False, False, 'Apply both patches.'));
    LResult := LRuntime.Resume('multiple-preview');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual('Both applied.', LResult.Message);
    Assert.AreEqual(4, LExecutorObject.CallCount);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestEquivalentPreparedPatchCompletion(
  const AScenario: string; const AEquivalent: Boolean);
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
  LFirst, LSecond, LFileA, LFileB, LPrepareTool, LApplyTool: string;
begin
  LFileA := '{"targetFile":"A.pas","baseRevision":"old-a","proposedRevision":"new-a"}';
  LFileB := '{"targetFile":"B.pas","baseRevision":"old-b","proposedRevision":"new-b"}';
  LFirst := '{"previewId":"first",' + Copy(LFileA, 2, MaxInt);
  LSecond := StringReplace(LFirst, 'first', 'second', []);
  if AScenario = 'target' then
    LSecond := StringReplace(LSecond, 'A.pas', 'Other.pas', []);
  if AScenario = 'base' then
    LSecond := StringReplace(LSecond, 'old-a', 'other-old', []);
  if AScenario = 'proposed' then
    LSecond := StringReplace(LSecond, 'new-a', 'other-new', []);
  if AScenario = 'missing' then
    LSecond := StringReplace(LSecond, ',"proposedRevision":"new-a"', '', []);
  LPrepareTool := 'PreparePatch';
  LApplyTool := 'ApplyPatch';
  if (AScenario = 'group') or (AScenario = 'partial') then
  begin
    LPrepareTool := 'PrepareMultiFilePatch';
    LApplyTool := 'ApplyMultiFilePatch';
    LFirst := '{"previewId":"first","files":[' + LFileA + ',' + LFileB + ']}';
    LSecond := '{"previewId":"second","files":[' + LFileB + ',' + LFileA + ']}';
    if AScenario = 'partial' then
      LSecond := '{"previewId":"second","files":[' + LFileA + ']}';
  end;
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded(LFirst));
  LExecutorObject.OnExecute :=
    procedure
    begin
      if LExecutorObject.CallCount = 2 then
        LExecutorObject.ToolResult := TRadIAToolResult.Failed('unknown_preview', 'The preview was not prepared.')
      else if LExecutorObject.CallCount = 3 then
        LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(LSecond);
    end;
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Apply the change.', '[{"title":"Apply the change"}]'),
    TRadIAAgentDecision.CallTool(LPrepareTool, '{"targetFile":"A.pas"}'),
    TRadIAAgentDecision.CallTool(LApplyTool, '{"previewId":"incorrect-id"}'),
    TRadIAAgentDecision.CallTool(LPrepareTool, '{"targetFile":"A.pas","retry":true}'),
    TRadIAAgentDecision.CallTool(LApplyTool, '{"previewId":"second"}'),
    TRadIAAgentDecision.Complete('Replacement applied.'),
    TRadIAAgentDecision.CallTool(LApplyTool, '{"previewId":"first"}'),
    TRadIAAgentDecision.Complete('Both applied.')]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LRuntime.Start('Apply the change in memory only.', 'equivalent-preview', 'project',
      TRadIAAgentLimits.Default, TRadIAAgentExecutionContract.Create(32, 20, 5, False, False, 'Apply the change.'));
    LResult := LRuntime.Resume('equivalent-preview');
    Assert.AreEqual(asCompleted, LResult.Status);
    if AEquivalent then
    begin
      Assert.AreEqual('Replacement applied.', LResult.Message);
      Assert.AreEqual(4, LExecutorObject.CallCount);
    end
    else
    begin
      Assert.AreEqual('Both applied.', LResult.Message);
      Assert.AreEqual(5, LExecutorObject.CallCount);
    end;
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestPreparedPatchCannotCompleteBeforeApply;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{"previewId":"preview-1"}')
  );
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Approve correction plan.',
      '[{"title":"Prepare and apply a patch"}]'
    ),
    TRadIAAgentDecision.CallTool(
      'PreparePatch',
      '{"targetFile":"Unit1.pas"}'
    ),
    TRadIAAgentDecision.Complete('Patch was prepared.'),
    TRadIAAgentDecision.CallTool('ApplyPatch', '{"previewId":"preview-1"}'),
    TRadIAAgentDecision.Complete('Patch was applied.')
  ]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Correct the source.',
      'prepared-patch-session',
      'project',
      TRadIAAgentLimits.Default,
      TRadIAAgentExecutionContract.Create(
        32,
        20,
        5,
        False,
        False,
        'Apply the reviewed patch.'
      )
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('prepared-patch-session');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual('Patch was applied.', LResult.Message);
    Assert.AreEqual(2, LExecutorObject.CallCount);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestProviderDoesNotExpandCatalogFromToolResults;
var
  LProvider: IRadIAAgentDecisionProvider;
  LService: IRadIAService;
  LServiceObject: TRadIAMockAgentService;
begin
  LServiceObject := TRadIAMockAgentService.Create(
    '{"kind":"complete","message":"Done."}'
  );
  LService := LServiceObject;
  LProvider := TRadIAAgentServiceDecisionProvider.Create(
    LService,
    [],
    TRadIAAgentProviderSettings.Default(
      '[{"name":"ReadFile"},{"name":"SearchProjectKnowledge"},' +
        '{"name":"GetKnowledgeDocument"}]'
    )
  );

  LProvider.NextDecision(
    '{"objective":"Inspect the active source file.","planApproved":true,' +
      '"steps":[{"toolName":"SearchProjectKnowledge",' +
      '"result":"knowledge document result"}]}'
  );

  Assert.Contains(LServiceObject.Prompt, '"name":"ReadFile"');
  Assert.DoesNotContain(
    LServiceObject.Prompt,
    '"name":"SearchProjectKnowledge"'
  );
  Assert.DoesNotContain(
    LServiceObject.Prompt,
    '"name":"GetKnowledgeDocument"'
  );
end;

procedure TTestRadIAAgentRuntime.
  TestMutationRequiresSuccessfulBuildBeforeCompletion;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStoreObject: TRadIAMemoryAgentCheckpointStore;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{"status":"succeeded"}')
  );
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Approve correction plan.',
      '[{"title":"Correct and validate"}]'
    ),
    TRadIAAgentDecision.CallTool(
      'ApplyPatch',
      '{"previewId":"p1","targetFile":"Source/Unit1.pas"}'
    ),
    TRadIAAgentDecision.Complete('Too early.'),
    TRadIAAgentDecision.CallTool('BuildProject', '{"mode":"make"}'),
    TRadIAAgentDecision.Complete('Correction validated.')
  ]);
  LStoreObject := TRadIAMemoryAgentCheckpointStore.Create;
  LStore := LStoreObject;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Correct the source and validate it.',
      'validation-gate-session',
      'project',
      TRadIAAgentLimits.Default
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('validation-gate-session');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual('Correction validated.', LResult.Message);
    Assert.AreEqual(2, LExecutorObject.CallCount);
    Assert.Contains(LStoreObject.SnapshotJson, '"risk":"reversibleWrite"');
    Assert.Contains(LStoreObject.SnapshotJson, '"buildStatus":"succeeded"');
    Assert.Contains(
      LStoreObject.SnapshotJson.Replace('\/', '/'),
      '"affectedFiles":["Source/Unit1.pas"]'
    );
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.
  TestProjectCreationRejectsCompletionBeforeRequiredJourney;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{"status":"succeeded"}')
  );
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Approve project creation.',
      '[{"title":"Create and validate"}]'
    ),
    TRadIAAgentDecision.Complete('Stopped after inspection.'),
    TRadIAAgentDecision.CallTool('PreviewProjectTemplate', '{}'),
    TRadIAAgentDecision.CallTool('CreateProjectFromTemplate', '{}'),
    TRadIAAgentDecision.CallTool('OpenCreatedProject', '{}'),
    TRadIAAgentDecision.CallTool('BuildProject', '{}'),
    TRadIAAgentDecision.Complete('Project created and built.')
  ]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Create a Delphi project from the user requirements.',
      'project-creation-gate-session',
      '',
      TRadIAAgentLimits.Default
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('project-creation-gate-session');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual(
      'The requested project was created, opened in Delphi, and built successfully.',
      LResult.Message
    );
    Assert.AreEqual(4, LExecutorObject.CallCount);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.
  TestProjectCreationRequiresExecutionOnlyWhenExplicit;
var
  LExecutor: IRadIAToolExecutor;
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LResult: TRadIAAgentRunResult;
  LRuntime: TRadIAAgentRuntime;
  LStore: IRadIAAgentCheckpointStore;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{"status":"succeeded"}')
  );
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Approve creation.', '[{"title":"Create"}]'),
    TRadIAAgentDecision.CallTool('PreviewProjectTemplate', '{}'),
    TRadIAAgentDecision.CallTool('CreateProjectFromTemplate', '{}'),
    TRadIAAgentDecision.CallTool('OpenCreatedProject', '{}'),
    TRadIAAgentDecision.CallTool('BuildProject', '{}'),
    TRadIAAgentDecision.Complete('Build passed.'),
    TRadIAAgentDecision.CallTool('StartDebugging', '{}'),
    TRadIAAgentDecision.Complete('Project created, built, and executed.')
  ]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Create a Delphi project from the user requirements. ' +
        'User-provided context: runtimeValidation="required"',
      'explicit-runtime-gate-session',
      '',
      TRadIAAgentLimits.Default
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('explicit-runtime-gate-session');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual(
      'Project created, built, and executed.',
      LResult.Message
    );
    Assert.AreEqual(5, LExecutorObject.CallCount);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.
  TestProjectCreationDoesNotAutoCompleteBeforeRequestedTests;
var
  LExecutor: IRadIAToolExecutor;
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LResult: TRadIAAgentRunResult;
  LRuntime: TRadIAAgentRuntime;
  LStore: IRadIAAgentCheckpointStore;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{"status":"succeeded"}')
  );
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Create and test.', '[{"title":"Build and test"}]'),
    TRadIAAgentDecision.CallTool('PreviewProjectTemplate', '{}'),
    TRadIAAgentDecision.CallTool('CreateProjectFromTemplate', '{}'),
    TRadIAAgentDecision.CallTool('OpenCreatedProject', '{}'),
    TRadIAAgentDecision.CallTool('BuildProject', '{}'),
    TRadIAAgentDecision.CallTool('RunDUnitXTests', '{}'),
    TRadIAAgentDecision.Complete('Project created, built, and tested.')
  ]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Create a Delphi project from the user requirements. Execute o teste.',
      'project-tests-session',
      '',
      TRadIAAgentLimits.Default
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('project-tests-session');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual('Project created, built, and tested.', LResult.Message);
    Assert.AreEqual(5, LExecutorObject.CallCount);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.
  TestValidationSnapshotIncludesBuildDUnitXAndCoverageEvidence;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LResult: TRadIAAgentRunResult;
  LRuntime: TRadIAAgentRuntime;
  LStoreObject: TRadIAMemoryAgentCheckpointStore;
  LStore: IRadIAAgentCheckpointStore;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{}')
  );
  LExecutorObject.OnExecute :=
    procedure
    begin
      case LExecutorObject.CallCount of
        2:
          LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
            '{"status":"succeeded","durationMs":1250,' +
            '"messages":[{"text":"Hint"}]}'
          );
        3:
          LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
            '{"status":"succeeded","durationMs":2400,"report":{' +
            '"total":12,"passed":11,"failed":0,"errors":0,' +
            '"ignored":1}}'
          );
        4:
          LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
            '{"reportPath":"Output/Coverage/CodeCoverage_Summary.xml",' +
            '"summary":{"sourceFiles":16,"sourceLines":1000,' +
            '"coveredLines":815,"coveredPercent":81}}'
          );
        5:
          LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
            '{"state":"succeeded","completedActions":2}'
          );
        6:
          LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
            '{"phase":"verification","debuggerState":"stopped",' +
            '"eventSequence":41}'
          );
        7:
          LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
            '{"lastSequence":42,"events":[]}'
          );
      else
        LExecutorObject.ToolResult := TRadIAToolResult.Succeeded('{}');
      end;
    end;
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Approve validation plan.',
      '[{"title":"Change, build, and test"}]'
    ),
    TRadIAAgentDecision.CallTool('ApplyPatch', '{"previewId":"p1"}'),
    TRadIAAgentDecision.CallTool('BuildProject', '{"mode":"make"}'),
    TRadIAAgentDecision.CallTool(
      'RunDUnitXTests',
      '{"executablePath":"tests.exe"}'
    ),
    TRadIAAgentDecision.CallTool('GetCoverageSummary', '{}'),
    TRadIAAgentDecision.CallTool(
      'RunRuntimeScenario',
      '{"previewId":"runtime-preview"}'
    ),
    TRadIAAgentDecision.CallTool(
      'CaptureRuntimeEvidence',
      '{"phase":"verification"}'
    ),
    TRadIAAgentDecision.CallTool('GetDebugTimeline', '{}'),
    TRadIAAgentDecision.Complete('Validation evidence captured.')
  ]);
  LStoreObject := TRadIAMemoryAgentCheckpointStore.Create;
  LStore := LStoreObject;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Capture build and test evidence.',
      'validation-evidence-session',
      'project',
      TRadIAAgentLimits.Default
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('validation-evidence-session');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.Contains(LStoreObject.SnapshotJson, '"buildDurationMilliseconds":1250');
    Assert.Contains(LStoreObject.SnapshotJson, '"buildMessageCount":1');
    Assert.Contains(LStoreObject.SnapshotJson, '"testStatus":"succeeded"');
    Assert.Contains(LStoreObject.SnapshotJson, '"testDurationMilliseconds":2400');
    Assert.Contains(LStoreObject.SnapshotJson, '"testTotal":12');
    Assert.Contains(LStoreObject.SnapshotJson, '"testPassed":11');
    Assert.Contains(LStoreObject.SnapshotJson, '"testIgnored":1');
    Assert.Contains(LStoreObject.SnapshotJson, '"coverageAvailable":true');
    Assert.Contains(LStoreObject.SnapshotJson, '"coverageSourceFiles":16');
    Assert.Contains(LStoreObject.SnapshotJson, '"coverageCoveredLines":815');
    Assert.Contains(LStoreObject.SnapshotJson, '"coveragePercent":81');
    Assert.Contains(LStoreObject.SnapshotJson, '"executionRun":true');
    Assert.Contains(LStoreObject.SnapshotJson, '"executionPassed":true');
    Assert.Contains(
      LStoreObject.SnapshotJson,
      '"executionTool":"RunRuntimeScenario"'
    );
    Assert.Contains(LStoreObject.SnapshotJson, '"debugObserved":true');
    Assert.Contains(LStoreObject.SnapshotJson, '"debugState":"stopped"');
    Assert.Contains(LStoreObject.SnapshotJson, '"debugLastSequence":42');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.
  TestFailedBuildRequiresCorrectionAndSuccessfulRebuild;
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded('{"status":"succeeded"}')
  );
  LExecutorObject.OnExecute :=
    procedure
    begin
      if LExecutorObject.CallCount = 2 then
        LExecutorObject.ToolResult :=
          TRadIAToolResult.Succeeded('{"status":"failed"}')
      else
        LExecutorObject.ToolResult :=
          TRadIAToolResult.Succeeded('{"status":"succeeded"}');
    end;
  LExecutor := LExecutorObject;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Approve correction plan.',
      '[{"title":"Correct and validate"}]'
    ),
    TRadIAAgentDecision.CallTool('ApplyPatch', '{"previewId":"p1"}'),
    TRadIAAgentDecision.CallTool('BuildProject', '{"mode":"make"}'),
    TRadIAAgentDecision.Complete('Build still failed.'),
    TRadIAAgentDecision.CallTool('ApplyPatch', '{"previewId":"p2"}'),
    TRadIAAgentDecision.CallTool('BuildProject', '{"mode":"make"}'),
    TRadIAAgentDecision.Complete('Correction validated after rebuild.')
  ]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LResult := LRuntime.Start(
      'Correct the source after a failed build.',
      'failed-build-session',
      'project',
      TRadIAAgentLimits.Default
    );
    Assert.AreEqual(asAwaitingApproval, LResult.Status);
    LResult := LRuntime.Resume('failed-build-session');
    Assert.AreEqual(asCompleted, LResult.Status);
    Assert.AreEqual(
      'Correction validated after rebuild.',
      LResult.Message
    );
    Assert.AreEqual(4, LExecutorObject.CallCount);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestToolFailureIsAddedToDecisionContext;
var
  LExecutor: IRadIAToolExecutor;
  LProviderObject: TRadIAMockAgentDecisionProvider;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
begin
  LExecutor := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Failed('read_failed', 'File is unavailable.')
  );
  LProviderObject := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Approve failure handling.',
      '[{"title":"Try reading file"}]'
    ),
    TRadIAAgentDecision.CallTool('ReadFile', '{}'),
    TRadIAAgentDecision.Complete('Handled failure.')
  ]);
  LProvider := LProviderObject;
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LRuntime.Start(
      'Handle tool failure.',
      'failure-session',
      'project',
      TRadIAAgentLimits.Default
    );
    LRuntime.Resume('failure-session');
    Assert.Contains(LProviderObject.ContextJson, '"errorCode":"read_failed"');
    Assert.Contains(LProviderObject.ContextJson, 'File is unavailable.');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestDecisionContextCompactsWithoutChangingCheckpoint;
const
  CRepeatedLine = 'Running a deliberately verbose DUnitX fixture';
var
  LExecutor: IRadIAToolExecutor;
  LProviderObject: TRadIAMockAgentDecisionProvider;
  LProvider: IRadIAAgentDecisionProvider;
  LResultJson: string;
  LRuntime: TRadIAAgentRuntime;
  LStoreObject: TRadIAMemoryAgentCheckpointStore;
  LStore: IRadIAAgentCheckpointStore;
begin
  LResultJson := '{"status":"succeeded","output":"' +
    CRepeatedLine + '\r\n' + CRepeatedLine + '\r\n' +
    CRepeatedLine + '\r\nDone"}';
  LExecutor := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded(LResultJson)
  );
  LProviderObject := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan(
      'Approve compacted test execution.',
      '[{"title":"Run tests"}]'
    ),
    TRadIAAgentDecision.CallTool('RunDUnitXTests', '{}'),
    TRadIAAgentDecision.Complete('Tests completed.')
  ]);
  LProvider := LProviderObject;
  LStoreObject := TRadIAMemoryAgentCheckpointStore.Create;
  LStore := LStoreObject;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LRuntime.Start(
      'Run verbose tests.',
      'compaction-session',
      'project',
      TRadIAAgentLimits.Default
    );
    LRuntime.Resume('compaction-session');
    Assert.Contains(LProviderObject.ContextJson, '"applied":true');
    Assert.Contains(LProviderObject.ContextJson, 'repeated 2 times');
    Assert.Contains(LStoreObject.SnapshotJson, CRepeatedLine + '\\r\\n' +
      CRepeatedLine + '\\r\\n' + CRepeatedLine);
    Assert.DoesNotContain(LStoreObject.SnapshotJson, 'resultCompaction');
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestTaskSaveUsesAppliedRevision(const AToolName, AExpectedRevision: string);
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LProviderObject: TRadIAMockAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
  LActual: string;
  LArguments: TJSONObject;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded(
    '{"targetFile":"Task.pas","baseRevision":"base","proposedRevision":"new"}'));
  LExecutor := LExecutorObject;
  LExecutorObject.OnExecute :=
    procedure
    begin
      if LExecutorObject.LastToolName <> 'SaveActiveFile' then
        Exit;
      LActual := LExecutorObject.LastArgumentsJson;
      LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
        '{"fileName":"Task.pas","saved":true,"revision":"' + AExpectedRevision + '"}');
    end;
  LProviderObject := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Save the task.', '[{"title":"Save the task"}]'),
    TRadIAAgentDecision.CallTool(AToolName, '{"previewId":"reviewed"}'),
    TRadIAAgentDecision.CallTool('SaveActiveFile',
      '{"fileName":"Task.pas","expectedRevision":"mistyped"}'),
    TRadIAAgentDecision.Complete('Saved.')]);
  LProvider := LProviderObject;
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LRuntime.Start('Save the edited task file.', 'save-pin', 'project', TRadIAAgentLimits.Default,
      TRadIAAgentExecutionContract.Create(32, 20, 5, False, False, 'Save the task.'));
    LResult := LRuntime.Resume('save-pin');
    Assert.AreEqual(asCompleted, LResult.Status);
    LArguments := TJSONObject.ParseJSONValue(LActual) as TJSONObject;
    try
      Assert.AreEqual(AExpectedRevision, LArguments.GetValue<string>('expectedRevision'));
      Assert.AreEqual('Task.pas', LArguments.GetValue<string>('fileName'));
    finally
      LArguments.Free;
    end;
    Assert.Contains(LRuntime.SnapshotJson, 'requestedArguments');
    Assert.Contains(LRuntime.SnapshotJson, 'mistyped');
    Assert.DoesNotContain(LProviderObject.ContextJson, 'mistyped');
    Assert.AreEqual(2, LExecutorObject.CallCount);
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestBatchTaskSavePinsEachFile(const AToolName, AExpectedPrefix: string);
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LActual: string;
  LArguments: TJSONObject;
  LRevisions: TJSONArray;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded(
    '{"files":[{"targetFile":"A.pas","baseRevision":"base-A","proposedRevision":"new-A"},' +
    '{"targetFile":"B.pas","baseRevision":"base-B","proposedRevision":"new-B"}]}'));
  LExecutor := LExecutorObject;
  LExecutorObject.OnExecute :=
    procedure
    begin
      if LExecutorObject.LastToolName <> 'SaveTaskFiles' then
        Exit;
      LActual := LExecutorObject.LastArgumentsJson;
      LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
        '{"files":[{"fileName":"A.pas","saved":true},{"fileName":"B.pas","saved":true}],"saved":true}');
    end;
  LProvider := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Save both files.', '[{"title":"Save both files"}]'),
    TRadIAAgentDecision.CallTool(AToolName, '{"previewId":"reviewed"}'),
    TRadIAAgentDecision.CallTool('SaveTaskFiles',
      '{"fileNames":["B.pas","A.pas"],"expectedRevisions":["typo-B","typo-A"]}'),
    TRadIAAgentDecision.Complete('Saved.')]);
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LRuntime.Start('Save the changed task files.', 'batch-pin', 'project', TRadIAAgentLimits.Default,
      TRadIAAgentExecutionContract.Create(32, 20, 5, False, False, 'Save both files.'));
    Assert.AreEqual(asCompleted, LRuntime.Resume('batch-pin').Status);
    LArguments := TJSONObject.ParseJSONValue(LActual) as TJSONObject;
    try
      LRevisions := LArguments.GetValue<TJSONArray>('expectedRevisions');
      Assert.AreEqual(AExpectedPrefix + '-B', LRevisions[0].Value);
      Assert.AreEqual(AExpectedPrefix + '-A', LRevisions[1].Value);
      Assert.AreEqual(2, LArguments.GetValue<TJSONArray>('fileNames').Count);
    finally
      LArguments.Free;
    end;
    Assert.AreEqual(2, LExecutorObject.CallCount);
  finally
    LRuntime.Free;
  end;
end;

function TTestRadIAAgentRuntime.BuildSaveBoundaryArguments(const AScenario: string): string;
begin
  Result := '{"fileName":"Task.pas","expectedRevision":"mistyped"}';
  if AScenario = 'other' then
    Result := '{"fileName":"Other.pas","expectedRevision":"mistyped"}';
  if AScenario = 'implicit' then
    Result := '{"expectedRevision":"mistyped"}';
  if AScenario = 'unpinned' then
    Result := '{"fileName":"Task.pas"}';
end;

function TTestRadIAAgentRuntime.BuildSaveBoundaryGoal(const AScenario: string): string;
begin
  Result := 'Save the edited task file.';
  if AScenario = 'explicit' then
    Result := 'Save only at revision mistyped.';
  if AScenario = 'explicit-case' then
    Result := 'Save only at revision MiStYpEd.';
end;

function TTestRadIAAgentRuntime.BuildSaveBoundaryDecisions(
  const AScenario, ASaveArguments: string): TArray<TRadIAAgentDecision>;
var
  LDecisions: TList<TRadIAAgentDecision>;
begin
  LDecisions := TList<TRadIAAgentDecision>.Create;
  try
    LDecisions.Add(TRadIAAgentDecision.Plan('Save.', '[{"title":"Save"}]'));
    if AScenario = 'read' then
      LDecisions.Add(TRadIAAgentDecision.CallTool('GetEditorContent', '{}'))
    else
      LDecisions.Add(TRadIAAgentDecision.CallTool('ApplyPatch', '{"previewId":"reviewed"}'));
    if AScenario = 'changed' then
      LDecisions.Add(TRadIAAgentDecision.CallTool('GetEditorContent', '{}'));
    if AScenario = 'saved' then
      LDecisions.Add(TRadIAAgentDecision.CallTool('SaveActiveFile',
        '{"fileName":"Task.pas","expectedRevision":"new"}'));
    LDecisions.Add(TRadIAAgentDecision.CallTool('SaveActiveFile', ASaveArguments));
    LDecisions.Add(TRadIAAgentDecision.Complete('Saved.'));
    Result := LDecisions.ToArray;
  finally
    LDecisions.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestTaskSaveRevisionRepairKeepsBoundaries(const AScenario: string);
var
  LExecutorObject: TRadIAMockAgentToolExecutor;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
  LArguments: TJSONObject;
  LGoal, LSaveArguments, LActual, LExpected: string;
begin
  LExecutorObject := TRadIAMockAgentToolExecutor.Create(TRadIAToolResult.Succeeded(
    '{"targetFile":"Task.pas","baseRevision":"base","proposedRevision":"new"}'));
  LExecutor := LExecutorObject;
  LExecutorObject.OnExecute :=
    procedure
    begin
      if LExecutorObject.LastToolName = 'GetEditorContent' then
        LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
          '{"fileName":"Task.pas","revision":"user-edit","content":"User work"}');
      if LExecutorObject.LastToolName <> 'SaveActiveFile' then
        Exit;
      LActual := LExecutorObject.LastArgumentsJson;
      if (AScenario = 'unpinned') or ((AScenario = 'saved') and (LExecutorObject.CallCount = 2)) then
        LExecutorObject.ToolResult := TRadIAToolResult.Succeeded(
          '{"fileName":"Task.pas","revision":"new","saved":true}')
      else
        LExecutorObject.ToolResult := TRadIAToolResult.Failed('precondition_failed', 'Concurrent edit rejected.');
    end;
  LGoal := BuildSaveBoundaryGoal(AScenario);
  LSaveArguments := BuildSaveBoundaryArguments(AScenario);
  LProvider := TRadIAMockAgentDecisionProvider.Create(BuildSaveBoundaryDecisions(AScenario, LSaveArguments));
  LStore := TRadIAMemoryAgentCheckpointStore.Create;
  LRuntime := NewRuntime(LExecutor, LProvider, LStore);
  try
    LRuntime.Start(LGoal, 'pin-boundary', 'project', TRadIAAgentLimits.Default,
      TRadIAAgentExecutionContract.Create(32, 20, 5, False, False, 'Save only when safe.'));
    LResult := LRuntime.Resume('pin-boundary');
    if AScenario = 'unpinned' then
      Assert.AreEqual(asCompleted, LResult.Status)
    else
      Assert.AreEqual(asPaused, LResult.Status);
    LExpected := 'mistyped';
    if AScenario = 'conflict' then
      LExpected := 'new';
    if AScenario = 'unpinned' then
      LExpected := '';
    LArguments := TJSONObject.ParseJSONValue(LActual) as TJSONObject;
    try
      Assert.AreEqual(LExpected, LArguments.GetValue<string>('expectedRevision', ''));
    finally
      LArguments.Free;
    end;
  finally
    LRuntime.Free;
  end;
end;

procedure TTestRadIAAgentRuntime.TestBalancedSourceReadAvoidsUnnecessaryRecovery(const AToolName: string;
  const AContentLength, AContextLimit: Integer; const AInline: Boolean);
var
  LPreviousProfile, LContent, LDirectory: string;
  LExecutor: IRadIAToolExecutor;
  LProvider: IRadIAAgentDecisionProvider;
  LProviderObject: TRadIAMockAgentDecisionProvider;
  LStore: IRadIAAgentCheckpointStore;
  LResultStore: IRadIAAgentResultStore;
  LRuntime: TRadIAAgentRuntime;
  LContext, LResultJson: TJSONObject;
  LSteps: TJSONArray;
begin
  LPreviousProfile := System.SysUtils.GetEnvironmentVariable('RADIA_RESULT_COMPACTION_PROFILE');
  Winapi.Windows.SetEnvironmentVariable('RADIA_RESULT_COMPACTION_PROFILE', 'Balanced');
  try
    LContent := 'SOURCE_BEGIN' + StringOfChar('x', AContentLength - 22) + 'SOURCE_END';
    LExecutor := TRadIAMockAgentToolExecutor.Create(
      TRadIAToolResult.Succeeded('{"content":"' + LContent + '","truncated":false}'));
    LProviderObject := TRadIAMockAgentDecisionProvider.Create([
      TRadIAAgentDecision.Plan('Read the source.', '[{"title":"Read the source"}]'),
      TRadIAAgentDecision.CallTool(AToolName, '{}'),
      TRadIAAgentDecision.Complete('Read.')]);
    LProvider := LProviderObject;
    LStore := TRadIAMemoryAgentCheckpointStore.Create;
    LDirectory := TPath.Combine(TPath.GetTempPath, 'RadIA-BoundedRead-' + TGUID.NewGuid.ToString);
    LResultStore := TRadIAAgentFileResultStore.Create(LDirectory);
    LRuntime := TRadIAAgentRuntime.Create(LExecutor, LProvider, LStore, nil, nil, LResultStore);
    try
      LRuntime.Start('Analyze without changes.', 'bounded-source', 'project',
        TRadIAAgentLimits.Create(20, 3, 60000, 0, 0, AContextLimit));
      LRuntime.Resume('bounded-source');
      Assert.IsTrue(Length(LProviderObject.ContextJson) <= AContextLimit);
      LContext := TJSONObject.ParseJSONValue(LProviderObject.ContextJson) as TJSONObject;
      try
        LSteps := LContext.GetValue<TJSONArray>('steps');
        if AInline then
        begin
          LResultJson := TJSONObject.ParseJSONValue(
            TJSONObject(LSteps[0]).GetValue<string>('result')) as TJSONObject;
          try
            Assert.AreEqual(LContent, LResultJson.GetValue<string>('content', ''));
          finally
            LResultJson.Free;
          end;
        end
        else
          Assert.IsTrue(TJSONObject(LSteps[0]).GetValue<Boolean>('compactedHistory', False));
      finally
        LContext.Free;
      end;
    finally
      LRuntime.Free;
      if TDirectory.Exists(LDirectory) then
        TDirectory.Delete(LDirectory, True);
    end;
  finally
    Winapi.Windows.SetEnvironmentVariable('RADIA_RESULT_COMPACTION_PROFILE', PChar(LPreviousProfile));
  end;
end;

procedure TTestRadIAAgentRuntime.TestDecisionContextBudgetUsesRecoverableEnvelopes;
var
  LCheckpointDirectory: string;
  LExecutor: IRadIAToolExecutor;
  LLimits: TRadIAAgentLimits;
  LProviderObject: TRadIAMockAgentDecisionProvider;
  LProvider: IRadIAAgentDecisionProvider;
  LResultDirectory: string;
  LResultStore: IRadIAAgentResultStore;
  LRuntime: TRadIAAgentRuntime;
  LStore: IRadIAAgentCheckpointStore;
begin
  LCheckpointDirectory := TPath.Combine(
    TPath.GetTempPath,
    'RadIA-BudgetCheckpoint-' + TGUID.NewGuid.ToString
  );
  LResultDirectory := TPath.Combine(
    TPath.GetTempPath,
    'RadIA-BudgetResult-' + TGUID.NewGuid.ToString
  );
  LExecutor := TRadIAMockAgentToolExecutor.Create(
    TRadIAToolResult.Succeeded(
      '{"content":"' + StringOfChar('x', 10000) + '"}'
    )
  );
  LProviderObject := TRadIAMockAgentDecisionProvider.Create([
    TRadIAAgentDecision.Plan('Approve.', '[{"title":"Read repeatedly"}]'),
    TRadIAAgentDecision.CallTool('GetEditorContent', '{}'),
    TRadIAAgentDecision.CallTool('GetEditorContent', '{"step":2}'),
    TRadIAAgentDecision.CallTool('GetEditorContent', '{"step":3}'),
    TRadIAAgentDecision.CallTool('GetEditorContent', '{"step":4}'),
    TRadIAAgentDecision.CallTool('GetEditorContent', '{"step":5}'),
    TRadIAAgentDecision.CallTool('GetEditorContent', '{"step":6}'),
    TRadIAAgentDecision.CallTool('GetEditorContent', '{"step":7}'),
    TRadIAAgentDecision.CallTool('GetEditorContent', '{"step":8}'),
    TRadIAAgentDecision.CallTool('GetEditorContent', '{"step":9}'),
    TRadIAAgentDecision.CallTool('GetEditorContent', '{"step":10}'),
    TRadIAAgentDecision.Complete('Done.')
  ]);
  LProvider := LProviderObject;
  LStore := TRadIAAgentFileCheckpointStore.Create(LCheckpointDirectory);
  LResultStore := TRadIAAgentFileResultStore.Create(LResultDirectory);
  LRuntime := TRadIAAgentRuntime.Create(
    LExecutor,
    LProvider,
    LStore,
    nil,
    TRadIAResultCompactor.Create,
    LResultStore
  );
  try
    LLimits := TRadIAAgentLimits.Create(20, 3, 60000, 0, 0, 16000);
    LRuntime.Start('Respect context budget.', 'budget-session', 'project', LLimits);
    LRuntime.Resume('budget-session');
    Assert.IsTrue(Length(LProviderObject.ContextJson) <= 16000);
    Assert.Contains(LProviderObject.ContextJson, 'context-budget');
    Assert.Contains(LProviderObject.ContextJson, 'fullResultAvailable');
    Assert.Contains(LProviderObject.ContextJson, 'GetToolResultRange');
  finally
    LRuntime.Free;
    if TDirectory.Exists(LCheckpointDirectory) then
      TDirectory.Delete(LCheckpointDirectory, True);
    if TDirectory.Exists(LResultDirectory) then
      TDirectory.Delete(LResultDirectory, True);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTestRadIAAgentRuntime);

end.
