unit RadIA.Core.AgentRuntime;

interface

uses
  System.Generics.Collections,
  System.JSON,
  RadIA.Core.AgentResultStore,
  RadIA.Core.ResultCompactor,
  RadIA.Core.Tools;

type
  TRadIAAgentCompactionMetrics = record
    AppliedCount: Integer;
    CompactedCharacters: Int64;
    DurationMicroseconds: Int64;
    OriginalCharacters: Int64;
    RecoverableCount: Integer;
  end;

  TRadIAAgentStatus = (
    asIdle,
    asRunning,
    asAwaitingApproval,
    asPaused,
    asCompleted,
    asFailed,
    asCancelled
  );

  TRadIAAgentDecisionKind = (
    adPlan,
    adToolCall,
    adComplete,
    adFail
  );

  TRadIAAgentDecision = record
  private
    FKind: TRadIAAgentDecisionKind;
    FToolName: string;
    FArgumentsJson: string;
    FMessage: string;
    FPlanJson: string;
    FCompletionMessage: string;
  public
    class function Plan(
      const AMessage: string;
      const APlanJson: string
    ): TRadIAAgentDecision; static;
    class function CallTool(
      const AToolName: string;
      const AArgumentsJson: string
    ): TRadIAAgentDecision; static;
    class function Complete(
      const AMessage: string
    ): TRadIAAgentDecision; static;
    class function CallToolWithCompletion(const AToolName, AArgumentsJson,
      ACompletionMessage: string): TRadIAAgentDecision; static;
    class function Fail(
      const AMessage: string
    ): TRadIAAgentDecision; static;
    property Kind: TRadIAAgentDecisionKind read FKind;
    property ToolName: string read FToolName;
    property ArgumentsJson: string read FArgumentsJson;
    property Message: string read FMessage;
    property PlanJson: string read FPlanJson;
    property CompletionMessage: string read FCompletionMessage;
  end;

  TRadIAAgentLimits = record
  private
    FMaxSteps: Integer;
    FMaxRepeatedCalls: Integer;
    FMaxDurationMilliseconds: Integer;
    FMaxTotalTokens: Integer;
    FMaxEstimatedCostMicros: Int64;
    FMaxDecisionContextCharacters: Integer;
  public
    constructor Create(
      const AMaxSteps: Integer;
      const AMaxRepeatedCalls: Integer
    ); overload;
    constructor Create(
      const AMaxSteps: Integer;
      const AMaxRepeatedCalls: Integer;
      const AMaxDurationMilliseconds: Integer;
      const AMaxTotalTokens: Integer
    ); overload;
    constructor Create(
      const AMaxSteps: Integer;
      const AMaxRepeatedCalls: Integer;
      const AMaxDurationMilliseconds: Integer;
      const AMaxTotalTokens: Integer;
      const AMaxEstimatedCostMicros: Int64
    ); overload;
    constructor Create(
      const AMaxSteps: Integer;
      const AMaxRepeatedCalls: Integer;
      const AMaxDurationMilliseconds: Integer;
      const AMaxTotalTokens: Integer;
      const AMaxEstimatedCostMicros: Int64;
      const AMaxDecisionContextCharacters: Integer
    ); overload;
    class function Default: TRadIAAgentLimits; static;
    property MaxSteps: Integer read FMaxSteps;
    property MaxRepeatedCalls: Integer read FMaxRepeatedCalls;
    property MaxDurationMilliseconds: Integer
      read FMaxDurationMilliseconds;
    property MaxTotalTokens: Integer read FMaxTotalTokens;
    property MaxEstimatedCostMicros: Int64
      read FMaxEstimatedCostMicros;
    property MaxDecisionContextCharacters: Integer
      read FMaxDecisionContextCharacters;
  end;

  TRadIAAgentExecutionContract = record
  private
    FCompletionCriteria: string;
    FMaxFiles: Integer;
    FMaxOperations: Integer;
    FRequireBuild: Boolean;
    FRequireTests: Boolean;
    FSummaryEverySteps: Integer;
  public
    constructor Create(
      const AMaxFiles: Integer;
      const AMaxOperations: Integer;
      const ASummaryEverySteps: Integer;
      const ARequireBuild: Boolean;
      const ARequireTests: Boolean;
      const ACompletionCriteria: string
    );
    class function Default: TRadIAAgentExecutionContract; static;
    class function ForObjective(const AObjective: string): TRadIAAgentExecutionContract; static;
    class function IsEditorOnlyObjective(const AObjective: string): Boolean; static;
    property MaxFiles: Integer read FMaxFiles;
    property MaxOperations: Integer read FMaxOperations;
    property SummaryEverySteps: Integer read FSummaryEverySteps;
    property RequireBuild: Boolean read FRequireBuild;
    property RequireTests: Boolean read FRequireTests;
    property CompletionCriteria: string read FCompletionCriteria;
  end;

  TRadIAAgentRunResult = record
  private
    FStatus: TRadIAAgentStatus;
    FMessage: string;
    FStepCount: Integer;
    FRecoveryInput: string;
  public
    constructor Create(
      const AStatus: TRadIAAgentStatus;
      const AMessage: string;
      const AStepCount: Integer;
      const ARecoveryInput: string = ''
    );
    property Status: TRadIAAgentStatus read FStatus;
    property Message: string read FMessage;
    property StepCount: Integer read FStepCount;
    property RecoveryInput: string read FRecoveryInput;
  end;

  IRadIAAgentDecisionProvider = interface
    ['{B49ECA68-48A9-43AA-B515-4492713F86D7}']
    function NextDecision(
      const AContextJson: string
    ): TRadIAAgentDecision;
  end;

  IRadIAAgentUsageProvider = interface
    ['{29701872-59EA-46F2-A585-B76D485B9778}']
    function GetPromptTokens: Integer;
    function GetCompletionTokens: Integer;
    function GetTotalTokens: Integer;
    function GetEstimatedCostMicros: Int64;
    function GetPricingConfigured: Boolean;
  end;

  IRadIAAgentObserver = interface
    ['{0B396732-A83F-4675-A1C0-C4B2364DDAEE}']
    procedure AgentStateChanged(
      const ASnapshotJson: string
    );
  end;

  IRadIAAgentCheckpointStore = interface
    ['{9240630A-E571-4C08-98C6-0DA67FF1450D}']
    procedure Save(
      const ASessionId: string;
      const ASnapshotJson: string
    );
    function TryLoad(
      const ASessionId: string;
      out ASnapshotJson: string
    ): Boolean;
    procedure Delete(const ASessionId: string);
  end;

  IRadIAAgentCancellationControl = interface(
    IRadIAToolCancellationNotifier
  )
    ['{8B64F959-1A49-4BB0-9424-8B2EE0AC4B27}']
    procedure Request;
  end;

  TRadIAAgentCheckpointSummary = record
  private
    FPlanApproved: Boolean;
    FProjectId: string;
    FSessionId: string;
    FObjective: string;
    FStatus: string;
    FStepCount: Integer;
    FUpdatedAtUtc: string;
  public
    constructor Create(
      const ASessionId: string;
      const AObjective: string;
      const AStatus: string;
      const AStepCount: Integer;
      const AUpdatedAtUtc: string;
      const AProjectId: string;
      const APlanApproved: Boolean
    );
    property ProjectId: string read FProjectId;
    property PlanApproved: Boolean read FPlanApproved;
    property SessionId: string read FSessionId;
    property Objective: string read FObjective;
    property Status: string read FStatus;
    property StepCount: Integer read FStepCount;
    property UpdatedAtUtc: string read FUpdatedAtUtc;
  end;

  TRadIAAgentFileCheckpointStore = class(
    TInterfacedObject,
    IRadIAAgentCheckpointStore
  )
  private
    FDirectory: string;
    function CheckpointPath(const ASessionId: string): string;
    function ParseEditablePlan(const APlanJson: string): TJSONArray;
    procedure ValidateSessionId(const ASessionId: string);
  public
    constructor Create(const ADirectory: string);
    procedure Save(
      const ASessionId: string;
      const ASnapshotJson: string
    );
    function TryLoad(
      const ASessionId: string;
      out ASnapshotJson: string
    ): Boolean;
    function Search(
      const AQuery: string
    ): TArray<TRadIAAgentCheckpointSummary>;
    function SearchApproved(
      const AProjectId: string;
      const AMaxCount: Integer
    ): TArray<TRadIAAgentCheckpointSummary>;
    function UpdatePlan(
      const ASessionId: string;
      const APlanJson: string
    ): string;
    procedure Delete(const ASessionId: string);
  end;

  TRadIAAgentRuntime = class
  private type
    TRadIAAgentStep = record
      Index: Integer;
      ToolName: string;
      ArgumentsJson: string;
      RequestedArgumentsJson: string;
      CorrelationId: string;
      Success: Boolean;
      ResultJson: string;
      ResultArtifactId: string;
      ResultArtifactHash: string;
      ResultArtifactCharacters: Integer;
      ErrorCode: string;
      ErrorMessage: string;
      StartedElapsedMilliseconds: Int64;
      DurationMilliseconds: Int64;
      Mutation: Boolean;
      ReplayOfStepIndex: Integer;
      Risk: string;
      AffectedFiles: TArray<string>;
    end;
    TRadIAAgentValidationState = record
      MutationPending: Boolean;
      BuildPassed: Boolean;
      BuildStatus: string;
      BuildDurationMilliseconds: Int64;
      BuildMessageCount: Integer;
      TestsRun: Boolean;
      TestsPassed: Boolean;
      TestStatus: string;
      TestDurationMilliseconds: Int64;
      TestTotal: Integer;
      TestPassed: Integer;
      TestFailed: Integer;
      TestErrors: Integer;
      TestIgnored: Integer;
      CoverageAvailable: Boolean;
      CoverageReportPath: string;
      CoverageSourceFiles: Integer;
      CoverageSourceLines: Integer;
      CoverageCoveredLines: Integer;
      CoveragePercent: Integer;
      ExecutionRun: Boolean;
      ExecutionPassed: Boolean;
      ExecutionTool: string;
      ExecutionDurationMilliseconds: Int64;
      DebugObserved: Boolean;
      DebugState: string;
      DebugLastSequence: Int64;
    end;
  private
    FToolExecutor: IRadIAToolExecutor;
    FDescriptorProvider: IRadIAToolDescriptorProvider;
    FDecisionProvider: IRadIAAgentDecisionProvider;
    FUsageProvider: IRadIAAgentUsageProvider;
    FCheckpointStore: IRadIAAgentCheckpointStore;
    FObserver: IRadIAAgentObserver;
    FResultCompactor: IRadIAResultCompactor;
    FResultStore: IRadIAAgentResultStore;
    FCancellationToken: IRadIAAgentCancellationControl;
    FSteps: TList<TRadIAAgentStep>;
    FStatus: TRadIAAgentStatus;
    FObjective: string;
    FSessionId: string;
    FProjectId: string;
    FMessage: string;
    FStopReason: string;
    FPlanJson: string;
    FPlanApproved: Boolean;
    FLimits: TRadIAAgentLimits;
    FExecutionContract: TRadIAAgentExecutionContract;
    FPeriodicSummary: string;
    FBuildingDecisionContext: Boolean;
    FPauseRequested: Integer;
    FCancelRequested: Integer;
    FLastCallSignature: string;
    FRepeatedCallCount: Integer;
    FElapsedBeforeRunMilliseconds: Int64;
    FRunStartedTimestamp: Int64;
    FPromptTokensBeforeRun: Integer;
    FCompletionTokensBeforeRun: Integer;
    FEstimatedCostMicrosBeforeRun: Int64;
    FDecisionCount: Integer;
    FFirstDecisionDurationMilliseconds: Int64;
    FToolCallCount: Integer;
    FToolFailureCount: Integer;
    FSuppressedToolCallCount: Integer;
    FRepeatedDecisionCount: Integer;
    FRecoveredRepeatCount: Integer;
    FValidationRejectionCount: Integer;
    FReplayOfStepIndex: Integer;
    function ExecuteLoop: TRadIAAgentRunResult;
    function ExecuteDecision(
      const ADecision: TRadIAAgentDecision
    ): Boolean;
    function ExecuteToolDecision(
      const ADecision: TRadIAAgentDecision
    ): Boolean;
    function CanContinueLoop: Boolean;
    function HasRecentStepProgress: Boolean;
    function IsNovelSuccessfulStep(const AIndex: NativeInt): Boolean;
    function StepProgressFingerprint(
      const AStep: TRadIAAgentStep
    ): string;
    procedure ExecuteNextDecision;
    procedure HandleCompletionDecision(
      const ADecision: TRadIAAgentDecision
    );
    procedure HandleDecisionException(const AMessage: string);
    procedure HandlePlanDecision(
      const ADecision: TRadIAAgentDecision
    );
    function BuildSnapshotJson(const ACompactResults: Boolean): string;
    function BuildDecisionContextJson: string;
    function BuildValidationJson: TJSONObject;
    function BuildEvidenceMemory: TJSONArray;
    function HasReusableRead(const ADecision: TRadIAAgentDecision): Boolean;
    function BuildStepsJson(
      const ACompactResults: Boolean;
      const AProfile: TRadIACompactionProfile;
      out AMetrics: TRadIAAgentCompactionMetrics
    ): TJSONArray;
    function BuildStepJson(
      const AStep: TRadIAAgentStep;
      const ACompactResults: Boolean;
      const AProfile: TRadIACompactionProfile;
      const AResultBudget: Integer;
      var AMetrics: TRadIAAgentCompactionMetrics
    ): TJSONObject;
    function BuildCompactedStepResult(
      const AStep: TRadIAAgentStep;
      const AProfile: TRadIACompactionProfile;
      const AResultBudget: Integer;
      out ACompaction: TRadIAResultCompaction;
      out ARuleName: string
    ): string;
    procedure AddCompactionDetails(
      const AStepJson: TJSONObject;
      const AStep: TRadIAAgentStep;
      const ACompaction: TRadIAResultCompaction;
      const ACompactedResult: string;
      const ARuleName: string
    );
    function BuildCallSignature(
      const ADecision: TRadIAAgentDecision
    ): string;
    function CheckRepeatedCall(
      const ADecision: TRadIAAgentDecision
    ): Boolean;
    function DetectRecoveryInput: string;
    function TryRecoverCompletedArtifactRangeRepeat(
      const ADecision: TRadIAAgentDecision
    ): Boolean;
    function TryReuseSuccessfulRepeat(
      const ADecision: TRadIAAgentDecision
    ): Boolean;
    procedure AddToolStep(
      const ADecision: TRadIAAgentDecision;
      const ACorrelationId: string;
      const AResult: TRadIAToolResult;
      const AStartedElapsedMilliseconds: Int64;
      const ADurationMilliseconds: Int64;
      const AExecuted: Boolean = True;
      const ARequestedArgumentsJson: string = ''
    );
    procedure ChangeStatus(
      const AStatus: TRadIAAgentStatus;
      const AMessage: string;
      const AStopReason: string = ''
    );
    procedure NotifyAndCheckpoint;
    procedure LoadSnapshot(const ASnapshotJson: string);
    function LoadStep(
      const AStepJson: TJSONObject;
      const ADefaultIndex: Integer
    ): TRadIAAgentStep;
    function LoadAffectedFiles(
      const AStepJson: TJSONObject
    ): TArray<string>;
    procedure ResetRun;
    procedure ValidateStart(
      const AObjective: string;
      const ASessionId: string
    );
    function HasValidPlan: Boolean;
    function ElapsedMilliseconds: Int64;
    function FailedStopReason: string;
    function PausedStopReason: string;
    function RunStopReason: string;
    procedure LogRunSummary(
      const AInitialToolCallCount: Integer;
      const AInitialSuppressedToolCallCount: Integer;
      const AInitialElapsedMilliseconds: Int64
    );
    function CheckBudgets: Boolean;
    function CheckExecutionContract: Boolean;
    function CountAffectedFiles: Integer;
    function CountMutationOperations: Integer;
    function WouldExceedFileLimit(
      const ADecision: TRadIAAgentDecision
    ): Boolean;
    procedure UpdatePeriodicSummary;
    function BuildFinalReportJson: TJSONObject;
    function IsAmbiguityError(const AErrorCode: string): Boolean;
    function EffectivePromptTokens: Integer;
    function EffectiveCompletionTokens: Integer;
    function EffectiveTotalTokens: Integer;
    function EffectiveEstimatedCostMicros: Int64;
    function AnalyzeValidationState: TRadIAAgentValidationState;
    procedure ResetValidationForMutation(
      var AValidation: TRadIAAgentValidationState
    );
    procedure ApplyValidationEvidence(
      const AStep: TRadIAAgentStep;
      var AValidation: TRadIAAgentValidationState
    );
    procedure ApplyBuildEvidence(
      const AStep: TRadIAAgentStep;
      var AValidation: TRadIAAgentValidationState
    );
    procedure ApplyTestEvidence(
      const AStep: TRadIAAgentStep;
      var AValidation: TRadIAAgentValidationState
    );
    procedure ApplyExecutionEvidence(
      const AStep: TRadIAAgentStep;
      var AValidation: TRadIAAgentValidationState
    );
    procedure ApplyDebugEvidence(
      const AStep: TRadIAAgentStep;
      var AValidation: TRadIAAgentValidationState
    );
    procedure ApplyCoverageEvidence(
      const AStep: TRadIAAgentStep;
      var AValidation: TRadIAAgentValidationState
    );
    function IsMutationTool(const AToolName: string): Boolean;
    function HasUnsavedTaskPatch: Boolean;
    function HasUnsavedMultiFilePatch(const AIndex: Integer; const AResultJson: string): Boolean;
    function HasLaterPersistence(const AIndex: Integer; const AFileName: string): Boolean;
    function HasLaterDifferentRead(const AIndex: Integer; const AFileName, ARevision: string): Boolean;
    function PendingTaskSaveRevision(const AFileName: string): string;
    function ResolveTaskSaveRevision(const AFileName, ARequestedRevision: string): string;
    function NormalizeSingleTaskSave(const AArguments: TJSONObject): Boolean;
    function NormalizeBatchTaskSave(const AArguments: TJSONObject): Boolean;
    function NormalizeTaskSaveDecision(const ADecision: TRadIAAgentDecision;
      out ARequestedArguments: string): TRadIAAgentDecision;
    function CheckSelectedTool(const AToolName: string): Boolean;
    function ExecuteSelectedTool(const ARequest: TRadIAToolRequest;
      out AExecuted: Boolean): TRadIAToolResult;
    function HasUnappliedPreparedPatch: Boolean;
    class function PatchFileIdentity(const AFile: TJSONObject): string; static;
    class function PreparedPatchIdentity(const AResultJson: string): string; static;
    procedure RemoveAppliedPreviews(const AStep: TRadIAAgentStep;
      const APending: TDictionary<string, string>);
    function GetPreparedPreviewId(const AResultJson: string): string;
    function HasSuccessfulToolStep(const AToolName: string): Boolean;
    function IsProjectCreationObjective: Boolean;
    function ProjectCreationHasRequestedTestsOrCoverage: Boolean;
    function ProjectCreationRequiresExecution: Boolean;
    function ResolveRiskName(const AToolName: string): string;
    function ExtractAffectedFiles(
      const AArgumentsJson: string;
      const AResultJson: string
    ): TArray<string>;
    procedure CollectFilePaths(
      const AValue: TJSONValue;
      const AKey: string;
      const APaths: TList<string>
    );
    procedure AddUniqueFilePath(
      const APath: string;
      const APaths: TList<string>
    );
    function IsFilePathKey(const AKey: string): Boolean;
    function ValidationAllowsCompletion(
      out AMessage: string
    ): Boolean;
    function ProjectCreationAllowsCompletion(
      out AMessage: string
    ): Boolean;
    function TryCompleteToolResult(const ADecision: TRadIAAgentDecision; const ASucceeded: Boolean): Boolean;
    function TryCompleteValidatedProjectCreation(
      const AToolName: string
    ): Boolean;
  public
    constructor Create(
      const AToolExecutor: IRadIAToolExecutor;
      const ADecisionProvider: IRadIAAgentDecisionProvider;
      const ACheckpointStore: IRadIAAgentCheckpointStore;
      const AObserver: IRadIAAgentObserver
    ); overload;
    constructor Create(
      const AToolExecutor: IRadIAToolExecutor;
      const ADecisionProvider: IRadIAAgentDecisionProvider;
      const ACheckpointStore: IRadIAAgentCheckpointStore;
      const AObserver: IRadIAAgentObserver;
      const AResultCompactor: IRadIAResultCompactor;
      const AResultStore: IRadIAAgentResultStore
    ); overload;
    destructor Destroy; override;
    function Start(
      const AObjective: string;
      const ASessionId: string;
      const AProjectId: string;
      const ALimits: TRadIAAgentLimits
    ): TRadIAAgentRunResult; overload;
    function Start(
      const AObjective: string;
      const ASessionId: string;
      const AProjectId: string;
      const ALimits: TRadIAAgentLimits;
      const AExecutionContract: TRadIAAgentExecutionContract
    ): TRadIAAgentRunResult; overload;
    function Resume(
      const ASessionId: string
    ): TRadIAAgentRunResult;
    function ReplayStep(
      const ASessionId: string;
      const AStepIndex: Integer
    ): TRadIAAgentRunResult;
    procedure RequestPause;
    procedure RequestCancel;
    function SnapshotJson: string;
  end;

function RadIAAgentStatusName(
  const AStatus: TRadIAAgentStatus
): string;

implementation

uses
  Winapi.Windows,
  System.DateUtils,
  System.Diagnostics,
  System.Generics.Defaults,
  System.IOUtils,
  System.Math,
  System.Hash,
  System.StrUtils,
  System.Classes,
  System.SyncObjs,
  System.SysUtils,
  RadIA.Core.Logger;

type
  TRadIAAgentCancellationToken = class(
    TInterfacedObject,
    IRadIAAgentCancellationControl,
    IRadIAToolCancellationToken,
    IRadIAToolCancellationNotifier
  )
  private
    FCancellationCallback: TRadIAToolCancellationCallback;
    FRequested: Integer;
  public
    procedure ClearCancellationCallback;
    function GetCancellationRequested: Boolean;
    procedure Request;
    procedure SetCancellationCallback(
      const ACallback: TRadIAToolCancellationCallback
    );
  end;

function RadIAAgentStatusName(
  const AStatus: TRadIAAgentStatus
): string;
begin
  case AStatus of
    asIdle:
      Result := 'idle';
    asRunning:
      Result := 'running';
    asAwaitingApproval:
      Result := 'awaitingApproval';
    asPaused:
      Result := 'paused';
    asCompleted:
      Result := 'completed';
    asFailed:
      Result := 'failed';
    asCancelled:
      Result := 'cancelled';
  else
    Result := 'unknown';
  end;
end;

{ TRadIAAgentDecision }

class function TRadIAAgentDecision.Plan(
  const AMessage: string;
  const APlanJson: string
): TRadIAAgentDecision;
begin
  Result := Default(TRadIAAgentDecision);
  Result.FKind := adPlan;
  Result.FMessage := AMessage;
  Result.FPlanJson := APlanJson;
end;

class function TRadIAAgentDecision.CallTool(
  const AToolName: string;
  const AArgumentsJson: string
): TRadIAAgentDecision;
begin
  Result := Default(TRadIAAgentDecision);
  Result.FKind := adToolCall;
  Result.FToolName := AToolName;
  Result.FArgumentsJson := AArgumentsJson;
end;

class function TRadIAAgentDecision.CallToolWithCompletion(const AToolName, AArgumentsJson,
  ACompletionMessage: string): TRadIAAgentDecision;
begin
  Result := CallTool(AToolName, AArgumentsJson);
  Result.FCompletionMessage := Trim(ACompletionMessage);
end;

class function TRadIAAgentDecision.Complete(
  const AMessage: string
): TRadIAAgentDecision;
begin
  Result := Default(TRadIAAgentDecision);
  Result.FKind := adComplete;
  Result.FMessage := AMessage;
end;

class function TRadIAAgentDecision.Fail(
  const AMessage: string
): TRadIAAgentDecision;
begin
  Result := Default(TRadIAAgentDecision);
  Result.FKind := adFail;
  Result.FMessage := AMessage;
end;

{ TRadIAAgentLimits }

constructor TRadIAAgentLimits.Create(
  const AMaxSteps: Integer;
  const AMaxRepeatedCalls: Integer
);
begin
  Self := TRadIAAgentLimits.Create(
    AMaxSteps,
    AMaxRepeatedCalls,
    15 * 60 * 1000,
    100000,
    0,
    120000
  );
end;

constructor TRadIAAgentLimits.Create(
  const AMaxSteps: Integer;
  const AMaxRepeatedCalls: Integer;
  const AMaxDurationMilliseconds: Integer;
  const AMaxTotalTokens: Integer
);
begin
  Self := TRadIAAgentLimits.Create(
    AMaxSteps,
    AMaxRepeatedCalls,
    AMaxDurationMilliseconds,
    AMaxTotalTokens,
    0,
    120000
  );
end;

constructor TRadIAAgentLimits.Create(
  const AMaxSteps: Integer;
  const AMaxRepeatedCalls: Integer;
  const AMaxDurationMilliseconds: Integer;
  const AMaxTotalTokens: Integer;
  const AMaxEstimatedCostMicros: Int64
);
begin
  Self := TRadIAAgentLimits.Create(
    AMaxSteps,
    AMaxRepeatedCalls,
    AMaxDurationMilliseconds,
    AMaxTotalTokens,
    AMaxEstimatedCostMicros,
    120000
  );
end;

constructor TRadIAAgentLimits.Create(
  const AMaxSteps: Integer;
  const AMaxRepeatedCalls: Integer;
  const AMaxDurationMilliseconds: Integer;
  const AMaxTotalTokens: Integer;
  const AMaxEstimatedCostMicros: Int64;
  const AMaxDecisionContextCharacters: Integer
);
begin
  if (AMaxSteps < 1) or (AMaxSteps > 100) then
    raise EArgumentOutOfRangeException.Create(
      'Agent max steps must be between 1 and 100.'
    );
  if (AMaxRepeatedCalls < 1) or (AMaxRepeatedCalls > 10) then
    raise EArgumentOutOfRangeException.Create(
      'Agent repeated call limit must be between 1 and 10.'
    );
  if (AMaxDurationMilliseconds < 1000) or
    (AMaxDurationMilliseconds > 3600000) then
    raise EArgumentOutOfRangeException.Create(
      'Agent duration limit must be between 1000 and 3600000 ms.'
    );
  if (AMaxTotalTokens < 0) or (AMaxTotalTokens > 1000000) then
    raise EArgumentOutOfRangeException.Create(
      'Agent token limit must be between 0 and 1000000; zero disables the limit.'
    );
  if (AMaxEstimatedCostMicros < 0) or
    (AMaxEstimatedCostMicros > Int64(10000) * 1000000) then
    raise EArgumentOutOfRangeException.Create(
      'Agent cost limit must be between USD 0 and 10000.'
    );
  if (AMaxDecisionContextCharacters < 16000) or
    (AMaxDecisionContextCharacters > 1000000) then
    raise EArgumentOutOfRangeException.Create(
      'Agent decision context must be between 16000 and 1000000 characters.'
    );
  FMaxSteps := AMaxSteps;
  FMaxRepeatedCalls := AMaxRepeatedCalls;
  FMaxDurationMilliseconds := AMaxDurationMilliseconds;
  FMaxTotalTokens := AMaxTotalTokens;
  FMaxEstimatedCostMicros := AMaxEstimatedCostMicros;
  FMaxDecisionContextCharacters := AMaxDecisionContextCharacters;
end;

class function TRadIAAgentLimits.Default: TRadIAAgentLimits;
begin
  Result := TRadIAAgentLimits.Create(20, 3);
end;

{ TRadIAAgentExecutionContract }

constructor TRadIAAgentExecutionContract.Create(
  const AMaxFiles: Integer;
  const AMaxOperations: Integer;
  const ASummaryEverySteps: Integer;
  const ARequireBuild: Boolean;
  const ARequireTests: Boolean;
  const ACompletionCriteria: string
);
begin
  if (AMaxFiles < 1) or (AMaxFiles > 1000) then
    raise EArgumentOutOfRangeException.Create(
      'Agent file limit must be between 1 and 1000.'
    );
  if (AMaxOperations < 1) or (AMaxOperations > 100) then
    raise EArgumentOutOfRangeException.Create(
      'Agent operation limit must be between 1 and 100.'
    );
  if (ASummaryEverySteps < 1) or (ASummaryEverySteps > 100) then
    raise EArgumentOutOfRangeException.Create(
      'Agent summary interval must be between 1 and 100 steps.'
    );
  if Trim(ACompletionCriteria) = '' then
    raise EArgumentException.Create(
      'Agent completion criteria must not be empty.'
    );
  FMaxFiles := AMaxFiles;
  FMaxOperations := AMaxOperations;
  FSummaryEverySteps := ASummaryEverySteps;
  FRequireBuild := ARequireBuild;
  FRequireTests := ARequireTests;
  FCompletionCriteria := Trim(ACompletionCriteria);
end;

class function TRadIAAgentExecutionContract.Default:
  TRadIAAgentExecutionContract;
begin
  Result := TRadIAAgentExecutionContract.Create(
    32,
    20,
    5,
    True,
    False,
    'Complete the approved plan and satisfy every required validation gate.'
  );
end;

class function TRadIAAgentExecutionContract.ForObjective(
  const AObjective: string
): TRadIAAgentExecutionContract;
begin
  Result := Default;
  if IsEditorOnlyObjective(AObjective) then
  begin
    Result.FRequireBuild := False;
    Result.FCompletionCriteria :=
      'Apply the requested changes to editor buffers without saving files or running a build.';
  end;
end;

class function TRadIAAgentExecutionContract.IsEditorOnlyObjective(
  const AObjective: string
): Boolean;
const
  CEditorOnlyRequests: array[0..7] of string = (
    'writeMode="editorOnly"', 'do not save to disk', 'do not save files',
    'in memory only', 'sem salvar', 'não grave em disco', 'nao grave em disco',
    'somente em memória'
  );
var
  LRequest: string;
begin
  Result := False;
  for LRequest in CEditorOnlyRequests do
    if ContainsText(AObjective, LRequest) then
    begin
      Exit(True);
    end;
end;

constructor TRadIAAgentRunResult.Create(
  const AStatus: TRadIAAgentStatus;
  const AMessage: string;
  const AStepCount: Integer;
  const ARecoveryInput: string
);
begin
  FStatus := AStatus;
  FMessage := AMessage;
  FStepCount := AStepCount;
  FRecoveryInput := ARecoveryInput;
end;

{ TRadIAAgentCheckpointSummary }

constructor TRadIAAgentCheckpointSummary.Create(
  const ASessionId: string;
  const AObjective: string;
  const AStatus: string;
  const AStepCount: Integer;
  const AUpdatedAtUtc: string;
  const AProjectId: string;
  const APlanApproved: Boolean
);
begin
  FPlanApproved := APlanApproved;
  FProjectId := AProjectId;
  FSessionId := ASessionId;
  FObjective := AObjective;
  FStatus := AStatus;
  FStepCount := AStepCount;
  FUpdatedAtUtc := AUpdatedAtUtc;
end;

{ TRadIAAgentFileCheckpointStore }

constructor TRadIAAgentFileCheckpointStore.Create(
  const ADirectory: string
);
begin
  inherited Create;
  if Trim(ADirectory) = '' then
    raise EArgumentException.Create(
      'Agent checkpoint directory must not be empty.'
    );
  FDirectory := TPath.GetFullPath(ADirectory);
end;

function TRadIAAgentFileCheckpointStore.CheckpointPath(
  const ASessionId: string
): string;
begin
  ValidateSessionId(ASessionId);
  Result := TPath.Combine(FDirectory, ASessionId + '.json');
end;

procedure TRadIAAgentFileCheckpointStore.Delete(
  const ASessionId: string
);
var
  LPath: string;
begin
  LPath := CheckpointPath(ASessionId);
  if TFile.Exists(LPath) then
    TFile.Delete(LPath);
end;

function TRadIAAgentFileCheckpointStore.ParseEditablePlan(
  const APlanJson: string
): TJSONArray;
const
  MAX_DESCRIPTION_LENGTH = 2000;
  MAX_PLAN_STEPS = 50;
  MAX_TITLE_LENGTH = 200;
var
  LDescription: string;
  LIndex: Integer;
  LPlan: TJSONArray;
  LStep: TJSONObject;
  LTitle: string;
  LValue: TJSONValue;
begin
  LValue := TJSONObject.ParseJSONValue(APlanJson);
  if not (LValue is TJSONArray) then
  begin
    LValue.Free;
    raise EArgumentException.Create(
      'Agent plan must be a JSON array.'
    );
  end;
  LPlan := TJSONArray(LValue);
  try
    if (LPlan.Count < 1) or (LPlan.Count > MAX_PLAN_STEPS) then
      raise EArgumentException.Create(
        'Agent plan must contain between 1 and 50 steps.'
      );
    for LIndex := 0 to LPlan.Count - 1 do
    begin
      if not (LPlan[LIndex] is TJSONObject) then
        raise EArgumentException.Create(
          'Every agent plan step must be a JSON object.'
        );
      LStep := TJSONObject(LPlan[LIndex]);
      LTitle := Trim(LStep.GetValue<string>('title', ''));
      LDescription := LStep.GetValue<string>('description', '');
      if (LTitle = '') or (Length(LTitle) > MAX_TITLE_LENGTH) then
        raise EArgumentException.Create(
          'Agent plan step titles must contain between 1 and 200 characters.'
        );
      if Length(LDescription) > MAX_DESCRIPTION_LENGTH then
        raise EArgumentException.Create(
          'Agent plan step descriptions must not exceed 2000 characters.'
        );
    end;
  except
    LPlan.Free;
    raise;
  end;
  Result := LPlan;
end;

procedure TRadIAAgentFileCheckpointStore.Save(
  const ASessionId: string;
  const ASnapshotJson: string
);
var
  LPath: string;
begin
  LPath := CheckpointPath(ASessionId);
  TDirectory.CreateDirectory(FDirectory);
  TFile.WriteAllText(
    LPath,
    ASnapshotJson,
    TEncoding.UTF8
  );
end;

function TRadIAAgentFileCheckpointStore.Search(
  const AQuery: string
): TArray<TRadIAAgentCheckpointSummary>;
var
  LFileName: string;
  LFiles: TArray<string>;
  LList: TList<TRadIAAgentCheckpointSummary>;
  LObjective: string;
  LPlanApproved: Boolean;
  LProjectId: string;
  LQuery: string;
  LRoot: TJSONObject;
  LSessionId: string;
  LSnapshot: string;
  LStatus: string;
  LSteps: TJSONArray;
  LSummary: TRadIAAgentCheckpointSummary;
  LValue: TJSONValue;
begin
  Result := [];
  if not TDirectory.Exists(FDirectory) then
    Exit;
  LQuery := Trim(AQuery);
  LFiles := TDirectory.GetFiles(FDirectory, '*.json');
  LList := TList<TRadIAAgentCheckpointSummary>.Create;
  try
    for LFileName in LFiles do
    begin
      LSnapshot := TFile.ReadAllText(LFileName, TEncoding.UTF8);
      LValue := TJSONObject.ParseJSONValue(LSnapshot);
      if not (LValue is TJSONObject) then
      begin
        LValue.Free;
        Continue;
      end;
      LRoot := TJSONObject(LValue);
      try
        LSessionId := LRoot.GetValue<string>(
          'sessionId',
          TPath.GetFileNameWithoutExtension(LFileName)
        );
        LObjective := LRoot.GetValue<string>('objective', '');
        LPlanApproved := LRoot.GetValue<Boolean>('planApproved', False);
        LProjectId := LRoot.GetValue<string>('projectId', '');
        LStatus := LRoot.GetValue<string>('status', 'unknown');
        if (LQuery <> '') and
          not ContainsText(LSessionId, LQuery) and
          not ContainsText(LObjective, LQuery) and
          not ContainsText(LStatus, LQuery) then
          Continue;
        LSteps := LRoot.GetValue('steps') as TJSONArray;
        if Assigned(LSteps) then
          LSummary := TRadIAAgentCheckpointSummary.Create(
            LSessionId,
            LObjective,
            LStatus,
            LSteps.Count,
            DateToISO8601(TFile.GetLastWriteTimeUtc(LFileName), True),
            LProjectId,
            LPlanApproved
          )
        else
          LSummary := TRadIAAgentCheckpointSummary.Create(
            LSessionId,
            LObjective,
            LStatus,
            0,
            DateToISO8601(TFile.GetLastWriteTimeUtc(LFileName), True),
            LProjectId,
            LPlanApproved
          );
        LList.Add(LSummary);
      finally
        LRoot.Free;
      end;
    end;
    LList.Sort(
      TComparer<TRadIAAgentCheckpointSummary>.Construct(
        function(
          const ALeft: TRadIAAgentCheckpointSummary;
          const ARight: TRadIAAgentCheckpointSummary
        ): Integer
        begin
          Result := CompareText(ARight.UpdatedAtUtc, ALeft.UpdatedAtUtc);
        end
      )
    );
    Result := LList.ToArray;
  finally
    LList.Free;
  end;
end;

function TRadIAAgentFileCheckpointStore.SearchApproved(
  const AProjectId: string;
  const AMaxCount: Integer
): TArray<TRadIAAgentCheckpointSummary>;
var
  LList: TList<TRadIAAgentCheckpointSummary>;
  LSummary: TRadIAAgentCheckpointSummary;
begin
  Result := [];
  if (Trim(AProjectId) = '') or
    (AMaxCount < 1) or
    (AMaxCount > 200) then
    Exit;
  LList := TList<TRadIAAgentCheckpointSummary>.Create;
  try
    for LSummary in Search('') do
    begin
      if LSummary.PlanApproved and
        SameText(LSummary.Status, 'completed') and
        SameText(LSummary.ProjectId, AProjectId) then
        LList.Add(LSummary);
      if LList.Count >= AMaxCount then
        Break;
    end;
    Result := LList.ToArray;
  finally
    LList.Free;
  end;
end;

function TRadIAAgentFileCheckpointStore.UpdatePlan(
  const ASessionId: string;
  const APlanJson: string
): string;
var
  LPair: TJSONPair;
  LPlan: TJSONArray;
  LRoot: TJSONObject;
  LSnapshot: string;
  LSteps: TJSONArray;
  LValue: TJSONValue;
begin
  if not TryLoad(ASessionId, LSnapshot) then
    raise EArgumentException.Create(
      'Agent checkpoint was not found for the requested session.'
    );
  LValue := TJSONObject.ParseJSONValue(LSnapshot);
  if not (LValue is TJSONObject) then
  begin
    LValue.Free;
    raise EArgumentException.Create('Agent checkpoint is not valid JSON.');
  end;
  LRoot := TJSONObject(LValue);
  LPlan := nil;
  try
    if LRoot.GetValue<Integer>('schemaVersion', 0) <> 1 then
      raise EArgumentException.Create(
        'Agent checkpoint schema is not supported.'
      );
    if LRoot.GetValue<string>('sessionId', '') <> ASessionId then
      raise EArgumentException.Create(
        'Agent checkpoint session does not match the requested session.'
      );
    if not SameText(
      LRoot.GetValue<string>('status', ''),
      'awaitingApproval'
    ) or LRoot.GetValue<Boolean>('planApproved', False) then
      raise EInvalidOp.Create(
        'Agent plan can only be edited while awaiting approval.'
      );
    LSteps := LRoot.GetValue('steps') as TJSONArray;
    if Assigned(LSteps) and (LSteps.Count > 0) then
      raise EInvalidOp.Create(
        'Agent plan cannot be edited after tool execution has started.'
      );
    LPlan := ParseEditablePlan(APlanJson);
    LPair := LRoot.RemovePair('plan');
    LPair.Free;
    LRoot.AddPair('plan', LPlan);
    LPlan := nil;
    LPair := LRoot.RemovePair('message');
    LPair.Free;
    LRoot.AddPair('message', 'Plan updated and awaiting approval.');
    Result := LRoot.ToJSON;
    Save(ASessionId, Result);
  finally
    LPlan.Free;
    LRoot.Free;
  end;
end;

function TRadIAAgentFileCheckpointStore.TryLoad(
  const ASessionId: string;
  out ASnapshotJson: string
): Boolean;
var
  LPath: string;
begin
  LPath := CheckpointPath(ASessionId);
  Result := TFile.Exists(LPath);
  if Result then
    ASnapshotJson := TFile.ReadAllText(LPath, TEncoding.UTF8)
  else
    ASnapshotJson := '';
end;

procedure TRadIAAgentFileCheckpointStore.ValidateSessionId(
  const ASessionId: string
);
var
  LChar: Char;
begin
  if (ASessionId = '') or (Length(ASessionId) > 80) then
    raise EArgumentException.Create(
      'Agent session id must contain between 1 and 80 characters.'
    );
  for LChar in ASessionId do
  begin
    if not CharInSet(
      LChar,
      ['A'..'Z', 'a'..'z', '0'..'9', '-', '_']
    ) then
      raise EArgumentException.Create(
        'Agent session id contains unsupported characters.'
      );
  end;
end;

{ TRadIAAgentCancellationToken }

function TRadIAAgentCancellationToken.GetCancellationRequested: Boolean;
begin
  Result := TInterlocked.CompareExchange(FRequested, 0, 0) <> 0;
end;

procedure TRadIAAgentCancellationToken.Request;
var
  LCallback: TRadIAToolCancellationCallback;
begin
  TInterlocked.Exchange(FRequested, 1);
  TMonitor.Enter(Self);
  try
    LCallback := FCancellationCallback;
  finally
    TMonitor.Exit(Self);
  end;
  if Assigned(LCallback) then
    LCallback();
end;

procedure TRadIAAgentCancellationToken.ClearCancellationCallback;
begin
  TMonitor.Enter(Self);
  try
    FCancellationCallback := nil;
  finally
    TMonitor.Exit(Self);
  end;
end;

procedure TRadIAAgentCancellationToken.SetCancellationCallback(
  const ACallback: TRadIAToolCancellationCallback
);
var
  LInvokeNow: Boolean;
begin
  TMonitor.Enter(Self);
  try
    FCancellationCallback := ACallback;
    LInvokeNow := GetCancellationRequested;
  finally
    TMonitor.Exit(Self);
  end;
  if LInvokeNow and Assigned(ACallback) then
    ACallback();
end;

{ TRadIAAgentRuntime }

constructor TRadIAAgentRuntime.Create(
  const AToolExecutor: IRadIAToolExecutor;
  const ADecisionProvider: IRadIAAgentDecisionProvider;
  const ACheckpointStore: IRadIAAgentCheckpointStore;
  const AObserver: IRadIAAgentObserver
);
begin
  Create(
    AToolExecutor,
    ADecisionProvider,
    ACheckpointStore,
    AObserver,
    nil,
    nil
  );
end;

constructor TRadIAAgentRuntime.Create(
  const AToolExecutor: IRadIAToolExecutor;
  const ADecisionProvider: IRadIAAgentDecisionProvider;
  const ACheckpointStore: IRadIAAgentCheckpointStore;
  const AObserver: IRadIAAgentObserver;
  const AResultCompactor: IRadIAResultCompactor;
  const AResultStore: IRadIAAgentResultStore
);
begin
  inherited Create;
  if not Assigned(AToolExecutor) then
    raise EArgumentNilException.Create('AToolExecutor');
  if not Assigned(ADecisionProvider) then
    raise EArgumentNilException.Create('ADecisionProvider');
  if not Assigned(ACheckpointStore) then
    raise EArgumentNilException.Create('ACheckpointStore');

  FToolExecutor := AToolExecutor;
  Supports(
    AToolExecutor,
    IRadIAToolDescriptorProvider,
    FDescriptorProvider
  );
  FDecisionProvider := ADecisionProvider;
  Supports(ADecisionProvider, IRadIAAgentUsageProvider, FUsageProvider);
  FCheckpointStore := ACheckpointStore;
  FObserver := AObserver;
  FResultCompactor := AResultCompactor;
  if not Assigned(FResultCompactor) then
    FResultCompactor := TRadIAResultCompactor.Create;
  FResultStore := AResultStore;
  FSteps := TList<TRadIAAgentStep>.Create;
  FStatus := asIdle;
  FLimits := TRadIAAgentLimits.Default;
  FExecutionContract := TRadIAAgentExecutionContract.Default;
end;

destructor TRadIAAgentRuntime.Destroy;
begin
  FSteps.Free;
  inherited Destroy;
end;

procedure TRadIAAgentRuntime.AddToolStep(
  const ADecision: TRadIAAgentDecision;
  const ACorrelationId: string;
  const AResult: TRadIAToolResult;
  const AStartedElapsedMilliseconds: Int64;
  const ADurationMilliseconds: Int64;
  const AExecuted: Boolean;
  const ARequestedArgumentsJson: string
);
var
  LArtifact: TRadIAAgentResultArtifact;
  LDescriptor: TRadIAToolDescriptor;
  LEvent: TJSONObject;
  LKnownToolName: string;
  LStep: TRadIAAgentStep;
begin
  LStep := Default(TRadIAAgentStep);
  LStep.Index := 1;
  if FSteps.Count > 0 then
    LStep.Index := FSteps.Last.Index + 1;
  LStep.ToolName := ADecision.ToolName;
  LStep.ArgumentsJson := ADecision.ArgumentsJson;
  LStep.RequestedArgumentsJson := ARequestedArgumentsJson;
  LStep.CorrelationId := ACorrelationId;
  LStep.Success := AResult.Success;
  LStep.ResultJson := AResult.ContentJson;
  if Assigned(FResultStore) and (LStep.ResultJson <> '') and
    not SameText(ADecision.ToolName, 'GetToolResultRange') then
  begin
    LArtifact := FResultStore.Store(
      FSessionId,
      LStep.Index,
      LStep.ResultJson
    );
    LStep.ResultArtifactId := LArtifact.ArtifactId;
    LStep.ResultArtifactHash := LArtifact.Hash;
    LStep.ResultArtifactCharacters := LArtifact.CharacterCount;
  end;
  LStep.ErrorCode := AResult.ErrorCode;
  LStep.ErrorMessage := AResult.ErrorMessage;
  LStep.StartedElapsedMilliseconds := AStartedElapsedMilliseconds;
  LStep.DurationMilliseconds := Max(0, ADurationMilliseconds);
  LStep.Mutation := IsMutationTool(ADecision.ToolName);
  LStep.ReplayOfStepIndex := FReplayOfStepIndex;
  LStep.Risk := ResolveRiskName(ADecision.ToolName);
  if LStep.Mutation and LStep.Success then
    LStep.AffectedFiles := ExtractAffectedFiles(
      ADecision.ArgumentsJson,
      AResult.ContentJson
    )
  else
    LStep.AffectedFiles := [];
  FSteps.Add(LStep);
  if LStep.Success and IsNovelSuccessfulStep(FSteps.Count - 1) then
    FValidationRejectionCount := 0;
  if AExecuted and not LStep.Success then
    Inc(FToolFailureCount);
  try
    LKnownToolName := 'unknown';
    if Assigned(FDescriptorProvider) and
      FDescriptorProvider.TryGetToolDescriptor(LStep.ToolName, LDescriptor) then
      LKnownToolName := LDescriptor.Name;
    LEvent := TJSONObject.Create;
    try
      LEvent.AddPair('schemaVersion', TJSONNumber.Create(1));
      LEvent.AddPair('event', 'agentToolStep');
      LEvent.AddPair('runId', Copy(THashSHA2.GetHashString(FSessionId), 1, 16));
      LEvent.AddPair('stepIndex', TJSONNumber.Create(LStep.Index));
      LEvent.AddPair('toolName', LKnownToolName);
      LEvent.AddPair('risk', LStep.Risk);
      LEvent.AddPair('success', TJSONBool.Create(LStep.Success));
      LEvent.AddPair('executed', TJSONBool.Create(AExecuted));
      LEvent.AddPair('argumentsNormalized', TJSONBool.Create(ARequestedArgumentsJson <> ''));
      LEvent.AddPair('mutation', TJSONBool.Create(LStep.Mutation));
      LEvent.AddPair('durationMilliseconds', TJSONNumber.Create(LStep.DurationMilliseconds));
      LEvent.AddPair('resultCharacters', TJSONNumber.Create(Length(LStep.ResultJson)));
      LEvent.AddPair('affectedFileCount', TJSONNumber.Create(Length(LStep.AffectedFiles)));
      TLogger.Log(LEvent.ToJSON, 'AgentMetrics');
    finally
      LEvent.Free;
    end;
  except
    OutputDebugString(PChar('RadIA agent tool step metrics logging failed.'));
  end;
end;

function TRadIAAgentRuntime.AnalyzeValidationState:
  TRadIAAgentValidationState;
var
  LStep: TRadIAAgentStep;
begin
  Result := Default(TRadIAAgentValidationState);
  Result.BuildStatus := 'notRun';
  Result.TestStatus := 'notRun';
  for LStep in FSteps do
  begin
    if IsMutationTool(LStep.ToolName) and LStep.Success then
    begin
      ResetValidationForMutation(Result);
      Continue;
    end;
    if not Result.MutationPending then
      Continue;
    ApplyValidationEvidence(LStep, Result);
  end;
end;

procedure TRadIAAgentRuntime.ResetValidationForMutation(
  var AValidation: TRadIAAgentValidationState
);
begin
  AValidation := Default(TRadIAAgentValidationState);
  AValidation.MutationPending := True;
  AValidation.BuildStatus := 'notRun';
  AValidation.TestStatus := 'notRun';
end;

procedure TRadIAAgentRuntime.ApplyValidationEvidence(
  const AStep: TRadIAAgentStep;
  var AValidation: TRadIAAgentValidationState
);
begin
  if SameText(AStep.ToolName, 'BuildProject') then
    ApplyBuildEvidence(AStep, AValidation)
  else if SameText(AStep.ToolName, 'RunDUnitXTests') then
    ApplyTestEvidence(AStep, AValidation)
  else if SameText(AStep.ToolName, 'GetCoverageSummary') then
    ApplyCoverageEvidence(AStep, AValidation)
  else if SameText(AStep.ToolName, 'StartDebugging') or
    SameText(AStep.ToolName, 'RunRuntimeScenario') then
    ApplyExecutionEvidence(AStep, AValidation)
  else if SameText(AStep.ToolName, 'GetDebuggerState') or
    SameText(AStep.ToolName, 'GetDebugTimeline') or
    SameText(AStep.ToolName, 'WaitForDebuggerEvent') or
    SameText(AStep.ToolName, 'GetRuntimeScenarioStatus') or
    SameText(AStep.ToolName, 'CaptureRuntimeEvidence') or
    SameText(AStep.ToolName, 'CompareRuntimeEvidence') then
    ApplyDebugEvidence(AStep, AValidation);
end;

procedure TRadIAAgentRuntime.ApplyDebugEvidence(
  const AStep: TRadIAAgentStep;
  var AValidation: TRadIAAgentValidationState
);
var
  LRoot: TJSONObject;
begin
  if not AStep.Success then
    Exit;
  LRoot := TJSONObject.ParseJSONValue(AStep.ResultJson) as TJSONObject;
  if not Assigned(LRoot) then
    Exit;
  try
    AValidation.DebugObserved := True;
    if SameText(AStep.ToolName, 'GetDebugTimeline') then
      AValidation.DebugLastSequence := LRoot.GetValue<Int64>(
        'lastSequence',
        0
      )
    else
    begin
      AValidation.DebugState := LRoot.GetValue<string>(
        'state',
        LRoot.GetValue<string>(
          'debuggerState',
          LRoot.GetValue<string>('outcome', 'observed')
        )
      );
      AValidation.DebugLastSequence := LRoot.GetValue<Int64>(
        'eventSequence',
        AValidation.DebugLastSequence
      );
    end;
  finally
    LRoot.Free;
  end;
end;

procedure TRadIAAgentRuntime.ApplyExecutionEvidence(
  const AStep: TRadIAAgentStep;
  var AValidation: TRadIAAgentValidationState
);
begin
  AValidation.ExecutionRun := True;
  AValidation.ExecutionPassed := AStep.Success;
  AValidation.ExecutionTool := AStep.ToolName;
  AValidation.ExecutionDurationMilliseconds := AStep.DurationMilliseconds;
end;

procedure TRadIAAgentRuntime.ApplyCoverageEvidence(
  const AStep: TRadIAAgentStep;
  var AValidation: TRadIAAgentValidationState
);
var
  LRoot: TJSONObject;
  LSummary: TJSONObject;
  LValue: TJSONValue;
begin
  if not AStep.Success then
    Exit;
  LRoot := TJSONObject.ParseJSONValue(AStep.ResultJson) as TJSONObject;
  if not Assigned(LRoot) then
    Exit;
  try
    LValue := LRoot.GetValue('summary');
    if not (LValue is TJSONObject) then
      Exit;
    LSummary := TJSONObject(LValue);
    AValidation.CoverageAvailable := True;
    AValidation.CoverageReportPath := LRoot.GetValue<string>(
      'reportPath',
      ''
    );
    AValidation.CoverageSourceFiles := LSummary.GetValue<Integer>(
      'sourceFiles',
      0
    );
    AValidation.CoverageSourceLines := LSummary.GetValue<Integer>(
      'sourceLines',
      0
    );
    AValidation.CoverageCoveredLines := LSummary.GetValue<Integer>(
      'coveredLines',
      0
    );
    AValidation.CoveragePercent := LSummary.GetValue<Integer>(
      'coveredPercent',
      0
    );
  finally
    LRoot.Free;
  end;
end;

procedure TRadIAAgentRuntime.ApplyBuildEvidence(
  const AStep: TRadIAAgentStep;
  var AValidation: TRadIAAgentValidationState
);
var
  LMessages: TJSONArray;
  LRoot: TJSONObject;
  LValue: TJSONValue;
begin
  AValidation.BuildStatus := 'failed';
  AValidation.BuildDurationMilliseconds := AStep.DurationMilliseconds;
  AValidation.BuildMessageCount := 0;
  LRoot := TJSONObject.ParseJSONValue(AStep.ResultJson) as TJSONObject;
  if not Assigned(LRoot) then
  begin
    AValidation.BuildPassed := False;
    Exit;
  end;
  try
    AValidation.BuildStatus := LRoot.GetValue<string>('status', 'failed');
    AValidation.BuildDurationMilliseconds := LRoot.GetValue<Int64>(
      'durationMs',
      AStep.DurationMilliseconds
    );
    LValue := LRoot.GetValue('messages');
    if LValue is TJSONArray then
    begin
      LMessages := TJSONArray(LValue);
      AValidation.BuildMessageCount := LMessages.Count;
    end;
    AValidation.BuildPassed := AStep.Success and
      SameText(AValidation.BuildStatus, 'succeeded');
  finally
    LRoot.Free;
  end;
end;

procedure TRadIAAgentRuntime.ApplyTestEvidence(
  const AStep: TRadIAAgentStep;
  var AValidation: TRadIAAgentValidationState
);
var
  LReport: TJSONObject;
  LRoot: TJSONObject;
  LValue: TJSONValue;
begin
  AValidation.TestsRun := True;
  AValidation.TestStatus := 'failed';
  AValidation.TestDurationMilliseconds := AStep.DurationMilliseconds;
  LRoot := TJSONObject.ParseJSONValue(AStep.ResultJson) as TJSONObject;
  if not Assigned(LRoot) then
  begin
    AValidation.TestsPassed := False;
    Exit;
  end;
  try
    AValidation.TestStatus := LRoot.GetValue<string>('status', 'failed');
    AValidation.TestDurationMilliseconds := LRoot.GetValue<Int64>(
      'durationMs',
      AStep.DurationMilliseconds
    );
    LValue := LRoot.GetValue('report');
    if LValue is TJSONObject then
    begin
      LReport := TJSONObject(LValue);
      AValidation.TestTotal := LReport.GetValue<Integer>('total', 0);
      AValidation.TestPassed := LReport.GetValue<Integer>('passed', 0);
      AValidation.TestFailed := LReport.GetValue<Integer>('failed', 0);
      AValidation.TestErrors := LReport.GetValue<Integer>('errors', 0);
      AValidation.TestIgnored := LReport.GetValue<Integer>('ignored', 0);
    end;
    AValidation.TestsPassed := AStep.Success and
      SameText(AValidation.TestStatus, 'succeeded');
  finally
    LRoot.Free;
  end;
end;

function CanonicalAgentJson(const AValue: TJSONValue): string;
var
  LKeys: TStringList;
  LPair: TJSONPair;
  LKey: string;
  LIndex: Integer;
begin
  if not Assigned(AValue) then
    Exit('');
  if AValue is TJSONObject then
  begin
    LKeys := TStringList.Create;
    try
      LKeys.CaseSensitive := True;
      for LPair in TJSONObject(AValue) do
        LKeys.Add(LPair.JsonString.Value);
      LKeys.Sort;
      Result := '{';
      for LKey in LKeys do
        Result := Result + IntToStr(Length(LKey)) + ':' + LKey + ':' +
          CanonicalAgentJson(TJSONObject(AValue).GetValue(LKey)) + ';';
      Result := Result + '}';
    finally
      LKeys.Free;
    end;
    Exit;
  end;
  if AValue is TJSONArray then
  begin
    Result := '[';
    for LIndex := 0 to TJSONArray(AValue).Count - 1 do
      Result := Result + CanonicalAgentJson(TJSONArray(AValue)[LIndex]) + ',';
    Exit(Result + ']');
  end;
  Result := AValue.ToJSON;
end;

function AgentKnowledgeProgressFingerprint(const AResultJson: string): string;
var
  LRoot: TJSONValue;
  LValue: TJSONValue;
  LResults: TJSONArray;
  LEntry: TJSONValue;
  LKeys: TStringList;
begin
  Result := '';
  LRoot := TJSONObject.ParseJSONValue(AResultJson);
  try
    if not (LRoot is TJSONObject) then
      Exit;
    LValue := TJSONObject(LRoot).GetValue('results');
    if not (LValue is TJSONArray) then
      Exit;
    LResults := TJSONArray(LValue);
    LKeys := TStringList.Create;
    try
      for LEntry in LResults do
        if LEntry is TJSONObject then
          LKeys.Add(TJSONObject(LEntry).GetValue<string>('fileName', '') + #10 +
            TJSONObject(LEntry).GetValue<string>('revision', '') + #10 +
            IntToStr(TJSONObject(LEntry).GetValue<Integer>('startLine', 0)) + #10 +
            IntToStr(TJSONObject(LEntry).GetValue<Integer>('endLine', 0)) + #10 +
            TJSONObject(LEntry).GetValue<string>('content', ''));
      LKeys.Sort;
      if LKeys.Count > 0 then
        Result := THashSHA2.GetHashString(LKeys.Text);
    finally
      LKeys.Free;
    end;
  finally
    LRoot.Free;
  end;
end;

function TRadIAAgentRuntime.BuildCallSignature(
  const ADecision: TRadIAAgentDecision
): string;
var
  LValue: TJSONValue;
begin
  LValue := TJSONObject.ParseJSONValue(ADecision.ArgumentsJson);
  try
    Result := LowerCase(Trim(ADecision.ToolName)) + #10;
    if Assigned(LValue) then
      Result := Result + CanonicalAgentJson(LValue)
    else
      Result := Result + Trim(ADecision.ArgumentsJson);
  finally
    LValue.Free;
  end;
end;

function TRadIAAgentRuntime.HasReusableRead(
  const ADecision: TRadIAAgentDecision
): Boolean;
var
  LIndex: Integer;
  LDecision: TRadIAAgentDecision;
begin
  Result := False;
  if IndexText(ADecision.ToolName, ['ReadFile', 'SearchInFiles']) < 0 then
    Exit;
  for LIndex := FSteps.Count - 1 downto 0 do
  begin
    if FSteps[LIndex].Mutation or not FSteps[LIndex].Success or
      (IndexText(FSteps[LIndex].ToolName,
        ['SaveActiveFile', 'SaveTaskFiles', 'NavigateToFile', 'IndexProjectKnowledge', 'OpenCreatedProject']) >= 0) then
      Exit;
    LDecision := TRadIAAgentDecision.CallTool(
      FSteps[LIndex].ToolName, FSteps[LIndex].ArgumentsJson);
    if BuildCallSignature(LDecision) = BuildCallSignature(ADecision) then
      Exit(True);
  end;
end;

procedure AddAgentCriticalResultFields(const AEnvelope: TJSONObject; const AResultJson: string); forward;

function TRadIAAgentRuntime.BuildEvidenceMemory: TJSONArray;
var
  LIndex: NativeInt;
  LFirstStep: NativeInt;
  LItem: TJSONObject;
  LCharacters: Integer;
  LItemCharacters: Integer;
begin
  Result := TJSONArray.Create;
  LCharacters := 0;
  LFirstStep := FSteps.Count - 36;
  if LFirstStep < 0 then
    LFirstStep := 0;
  for LIndex := FSteps.Count - 5 downto LFirstStep do
  begin
    if not FSteps[LIndex].Success then
      Continue;
    LItem := TJSONObject.Create;
    try
      LItem.AddPair('tool', FSteps[LIndex].ToolName);
      LItem.AddPair('step', TJSONNumber.Create(FSteps[LIndex].Index));
      LItem.AddPair('artifactId', FSteps[LIndex].ResultArtifactId);
      LItem.AddPair('fullResultAvailable',
        TJSONBool.Create(FSteps[LIndex].ResultArtifactId <> ''));
      LItem.AddPair('arguments', Copy(FSteps[LIndex].ArgumentsJson, 1, 256));
      LItem.AddPair('mutation', TJSONBool.Create(FSteps[LIndex].Mutation));
      AddAgentCriticalResultFields(LItem, FSteps[LIndex].ResultJson);
      LItemCharacters := Length(LItem.ToJSON);
      if LCharacters + LItemCharacters > FLimits.MaxDecisionContextCharacters div 4 then
        Break;
      Inc(LCharacters, LItemCharacters);
      Result.AddElement(LItem);
      LItem := nil;
    finally
      LItem.Free;
    end;
  end;
end;

function TRadIAAgentRuntime.BuildDecisionContextJson: string;
begin
  FBuildingDecisionContext := True;
  try
    Result := BuildSnapshotJson(True);
  finally
    FBuildingDecisionContext := False;
  end;
end;

procedure TRadIAAgentRuntime.AddCompactionDetails(
  const AStepJson: TJSONObject;
  const AStep: TRadIAAgentStep;
  const ACompaction: TRadIAResultCompaction;
  const ACompactedResult: string;
  const ARuleName: string
);
var
  LCompactionJson: TJSONObject;
begin
  LCompactionJson := TJSONObject.Create;
  LCompactionJson.AddPair('applied', TJSONBool.Create(True));
  LCompactionJson.AddPair(
    'originalCharacters',
    TJSONNumber.Create(ACompaction.OriginalCharacters)
  );
  LCompactionJson.AddPair(
    'compactedCharacters',
    TJSONNumber.Create(Length(ACompactedResult))
  );
  LCompactionJson.AddPair('rule', ARuleName);
  LCompactionJson.AddPair(
    'durationMicroseconds',
    TJSONNumber.Create(ACompaction.DurationMicroseconds)
  );
  if AStep.ResultArtifactId <> '' then
  begin
    LCompactionJson.AddPair('fullResultAvailable', TJSONBool.Create(True));
    LCompactionJson.AddPair('artifactId', AStep.ResultArtifactId);
    LCompactionJson.AddPair('artifactHash', AStep.ResultArtifactHash);
    LCompactionJson.AddPair('recoveryTool', 'GetToolResultRange');
  end;
  AStepJson.AddPair('resultCompaction', LCompactionJson);
end;

function RadIACriticalFileMetadata(const AFiles: TJSONArray): TJSONArray;
const
  CFields: array[0..5] of string = ('fileName', 'targetFile', 'revision',
    'baseRevision', 'proposedRevision', 'saved');
var
  LFile: TJSONValue;
  LItem: TJSONObject;
  LValue: TJSONValue;
  LField: string;
begin
  Result := TJSONArray.Create;
  try
    for LFile in AFiles do
      if LFile is TJSONObject then
      begin
        LItem := TJSONObject.Create;
        Result.AddElement(LItem);
        for LField in CFields do
        begin
          LValue := TJSONObject(LFile).GetValue(LField);
          if Assigned(LValue) then
            LItem.AddPair(LField, TJSONObject.ParseJSONValue(LValue.ToJSON));
        end;
      end;
  except
    Result.Free;
    raise;
  end;
end;

procedure AddAgentCriticalResultFields(const AEnvelope: TJSONObject; const AResultJson: string);
const
  CFields: array[0..10] of string = ('previewId', 'targetFile', 'fileName', 'revision',
    'baseRevision', 'proposedRevision', 'saved', 'status', 'truncated', 'files', 'state');
var
  LRoot: TJSONValue;
  LValue: TJSONValue;
  LField: string;
  LFiles: TJSONArray;
begin
  LRoot := TJSONObject.ParseJSONValue(AResultJson);
  try
    if not (LRoot is TJSONObject) then
      Exit;
    for LField in CFields do
    begin
      LValue := TJSONObject(LRoot).GetValue(LField);
      if (LField = 'files') and (LValue is TJSONArray) then
      begin
        if TJSONArray(LValue).Count > 32 then
          Continue;
        LFiles := RadIACriticalFileMetadata(TJSONArray(LValue));
        try
          if Length(LFiles.ToJSON) <= 1024 then
          begin
            AEnvelope.AddPair(LField, LFiles);
            LFiles := nil;
          end;
        finally
          LFiles.Free;
        end;
        Continue;
      end;
      if Assigned(LValue) and (Length(LValue.ToJSON) <= 1024) then
        AEnvelope.AddPair(LField, TJSONObject.ParseJSONValue(LValue.ToJSON));
    end;
  finally
    LRoot.Free;
  end;
end;

function TRadIAAgentRuntime.BuildCompactedStepResult(
  const AStep: TRadIAAgentStep;
  const AProfile: TRadIACompactionProfile;
  const AResultBudget: Integer;
  out ACompaction: TRadIAResultCompaction;
  out ARuleName: string
): string;
var
  LEnvelopeJson: TJSONObject;
begin
  ACompaction := FResultCompactor.CompactResult(
    AStep.ToolName,
    AStep.ResultJson,
    AProfile
  );
  Result := ACompaction.CompactedJson;
  ARuleName := ACompaction.RuleName;
  if (AProfile = cpOff) or (Length(Result) <= AResultBudget) or
    (AStep.ResultArtifactId = '') then
    Exit;
  // A bounded source read is cheaper inline than another model turn to recover its artifact.
  if AStep.Success and SameText(AStep.ToolName, 'GetEditorContent') and
    (AProfile = cpBalanced) and (AResultBudget > 512) and
    (Length(Result) <= Min(4096, AResultBudget * 2)) then
    Exit;
  LEnvelopeJson := TJSONObject.Create;
  try
    LEnvelopeJson.AddPair('compactedHistory', TJSONBool.Create(True));
    LEnvelopeJson.AddPair('toolName', AStep.ToolName);
    LEnvelopeJson.AddPair('success', TJSONBool.Create(AStep.Success));
    LEnvelopeJson.AddPair('artifactId', AStep.ResultArtifactId);
    LEnvelopeJson.AddPair('artifactHash', AStep.ResultArtifactHash);
    AddAgentCriticalResultFields(LEnvelopeJson, AStep.ResultJson);
    LEnvelopeJson.AddPair(
      'originalCharacters',
      TJSONNumber.Create(Length(AStep.ResultJson))
    );
    Result := LEnvelopeJson.ToJSON;
    ARuleName := 'context-budget';
  finally
    LEnvelopeJson.Free;
  end;
end;

function TRadIAAgentRuntime.BuildStepJson(
  const AStep: TRadIAAgentStep;
  const ACompactResults: Boolean;
  const AProfile: TRadIACompactionProfile;
  const AResultBudget: Integer;
  var AMetrics: TRadIAAgentCompactionMetrics
): TJSONObject;
var
  LCompactedResult: string;
  LCompaction: TRadIAResultCompaction;
  LFile: string;
  LFileArray: TJSONArray;
  LRuleName: string;
begin
  Result := TJSONObject.Create;
  Result.AddPair('index', TJSONNumber.Create(AStep.Index));
  Result.AddPair('toolName', AStep.ToolName);
  Result.AddPair('arguments', AStep.ArgumentsJson);
  if not FBuildingDecisionContext and (AStep.RequestedArgumentsJson <> '') then
    Result.AddPair('requestedArguments', AStep.RequestedArgumentsJson);
  Result.AddPair('correlationId', AStep.CorrelationId);
  Result.AddPair('success', TJSONBool.Create(AStep.Success));
  if ACompactResults then
  begin
    LCompactedResult := BuildCompactedStepResult(
      AStep,
      AProfile,
      AResultBudget,
      LCompaction,
      LRuleName
    );
    if SameText(LRuleName, 'context-budget') then
    begin
      Inc(AMetrics.AppliedCount);
      Inc(AMetrics.OriginalCharacters, Length(AStep.ResultJson));
      Inc(AMetrics.CompactedCharacters, Length(LCompactedResult));
      Inc(AMetrics.DurationMicroseconds, LCompaction.DurationMicroseconds);
      Inc(AMetrics.RecoverableCount);
      Result.Free;
      Result := TJSONObject.Create;
      Result.AddPair('index', TJSONNumber.Create(AStep.Index));
      Result.AddPair('toolName', AStep.ToolName);
      Result.AddPair('success', TJSONBool.Create(AStep.Success));
      Result.AddPair('compactedHistory', TJSONBool.Create(True));
      Result.AddPair('artifactId', AStep.ResultArtifactId);
      AddAgentCriticalResultFields(Result, AStep.ResultJson);
      Exit;
    end;
    Result.AddPair('result', LCompactedResult);
    if LCompaction.Compacted or
      (LCompactedResult <> LCompaction.CompactedJson) then
    begin
      Inc(AMetrics.AppliedCount);
      Inc(AMetrics.OriginalCharacters, Length(AStep.ResultJson));
      Inc(AMetrics.CompactedCharacters, Length(LCompactedResult));
      Inc(AMetrics.DurationMicroseconds, LCompaction.DurationMicroseconds);
      if AStep.ResultArtifactId <> '' then
        Inc(AMetrics.RecoverableCount);
      AddCompactionDetails(
        Result,
        AStep,
        LCompaction,
        LCompactedResult,
        LRuleName
      );
    end;
  end
  else
  begin
    Result.AddPair('result', AStep.ResultJson);
    if AStep.ResultArtifactId <> '' then
    begin
      Result.AddPair('resultArtifactId', AStep.ResultArtifactId);
      Result.AddPair('resultArtifactHash', AStep.ResultArtifactHash);
      Result.AddPair(
        'resultArtifactCharacters',
        TJSONNumber.Create(AStep.ResultArtifactCharacters)
      );
    end;
  end;
  Result.AddPair('errorCode', AStep.ErrorCode);
  Result.AddPair('errorMessage', AStep.ErrorMessage);
  Result.AddPair(
    'startedElapsedMilliseconds',
    TJSONNumber.Create(AStep.StartedElapsedMilliseconds)
  );
  Result.AddPair(
    'durationMilliseconds',
    TJSONNumber.Create(AStep.DurationMilliseconds)
  );
  Result.AddPair('mutation', TJSONBool.Create(AStep.Mutation));
  Result.AddPair(
    'replayOfStepIndex',
    TJSONNumber.Create(AStep.ReplayOfStepIndex)
  );
  Result.AddPair('risk', AStep.Risk);
  LFileArray := TJSONArray.Create;
  for LFile in AStep.AffectedFiles do
    LFileArray.Add(LFile);
  Result.AddPair('affectedFiles', LFileArray);
end;

function TRadIAAgentRuntime.BuildStepsJson(
  const ACompactResults: Boolean;
  const AProfile: TRadIACompactionProfile;
  out AMetrics: TRadIAAgentCompactionMetrics
): TJSONArray;
var
  LFirstStepIndex: NativeInt;
  LIndex: NativeInt;
  LResultBudget: Integer;
  LStep: TRadIAAgentStep;
  LStepCount: Integer;
begin
  AMetrics := Default(TRadIAAgentCompactionMetrics);
  LStepCount := 0;
  for LStep in FSteps do
    Inc(LStepCount);
  LResultBudget := Min(
    4096,
    Max(
      512,
      (FLimits.MaxDecisionContextCharacters - 24000) div
        Max(1, LStepCount)
    )
  );
  if AProfile = cpBalanced then
    LResultBudget := Max(512, LResultBudget div 2);
  Result := TJSONArray.Create;
  LFirstStepIndex := 0;
  if FBuildingDecisionContext and (FSteps.Count > 4) then
    LFirstStepIndex := FSteps.Count - 4;
  for LIndex := LFirstStepIndex to FSteps.Count - 1 do
    Result.AddElement(
      BuildStepJson(
        FSteps[LIndex],
        ACompactResults,
        AProfile,
        LResultBudget,
        AMetrics
      )
    );
end;

function TRadIAAgentRuntime.BuildValidationJson: TJSONObject;
var
  LValidation: TRadIAAgentValidationState;
  LCompletionMessage: string;
  LCanComplete: Boolean;
begin
  LValidation := AnalyzeValidationState;
  Result := TJSONObject.Create;
  LCanComplete := ValidationAllowsCompletion(LCompletionMessage);
  Result.AddPair('canComplete', TJSONBool.Create(LCanComplete));
  Result.AddPair('nextRequiredAction', LCompletionMessage);
  Result.AddPair(
    'mutationPending',
    TJSONBool.Create(LValidation.MutationPending)
  );
  Result.AddPair('buildPassed', TJSONBool.Create(LValidation.BuildPassed));
  Result.AddPair('buildStatus', LValidation.BuildStatus);
  Result.AddPair(
    'buildDurationMilliseconds',
    TJSONNumber.Create(LValidation.BuildDurationMilliseconds)
  );
  Result.AddPair(
    'buildMessageCount',
    TJSONNumber.Create(LValidation.BuildMessageCount)
  );
  Result.AddPair('testsRun', TJSONBool.Create(LValidation.TestsRun));
  Result.AddPair('testsPassed', TJSONBool.Create(LValidation.TestsPassed));
  Result.AddPair('testStatus', LValidation.TestStatus);
  Result.AddPair(
    'testDurationMilliseconds',
    TJSONNumber.Create(LValidation.TestDurationMilliseconds)
  );
  Result.AddPair('testTotal', TJSONNumber.Create(LValidation.TestTotal));
  Result.AddPair('testPassed', TJSONNumber.Create(LValidation.TestPassed));
  Result.AddPair('testFailed', TJSONNumber.Create(LValidation.TestFailed));
  Result.AddPair('testErrors', TJSONNumber.Create(LValidation.TestErrors));
  Result.AddPair('testIgnored', TJSONNumber.Create(LValidation.TestIgnored));
  Result.AddPair(
    'coverageAvailable',
    TJSONBool.Create(LValidation.CoverageAvailable)
  );
  Result.AddPair('coverageReportPath', LValidation.CoverageReportPath);
  Result.AddPair(
    'coverageSourceFiles',
    TJSONNumber.Create(LValidation.CoverageSourceFiles)
  );
  Result.AddPair(
    'coverageSourceLines',
    TJSONNumber.Create(LValidation.CoverageSourceLines)
  );
  Result.AddPair(
    'coverageCoveredLines',
    TJSONNumber.Create(LValidation.CoverageCoveredLines)
  );
  Result.AddPair(
    'coveragePercent',
    TJSONNumber.Create(LValidation.CoveragePercent)
  );
  Result.AddPair('executionRun', TJSONBool.Create(LValidation.ExecutionRun));
  Result.AddPair(
    'executionPassed',
    TJSONBool.Create(LValidation.ExecutionPassed)
  );
  Result.AddPair('executionTool', LValidation.ExecutionTool);
  Result.AddPair(
    'executionDurationMilliseconds',
    TJSONNumber.Create(LValidation.ExecutionDurationMilliseconds)
  );
  Result.AddPair('debugObserved', TJSONBool.Create(LValidation.DebugObserved));
  Result.AddPair('debugState', LValidation.DebugState);
  Result.AddPair(
    'debugLastSequence',
    TJSONNumber.Create(LValidation.DebugLastSequence)
  );
end;

function TRadIAAgentRuntime.BuildSnapshotJson(
  const ACompactResults: Boolean
): string;
var
  LContractJson: TJSONObject;
  LMetricsJson: TJSONObject;
  LMetrics: TRadIAAgentCompactionMetrics;
  LProfile: TRadIACompactionProfile;
  LRecoveryInput: string;
  LRoot: TJSONObject;
  LStepArray: TJSONArray;
begin
  if ACompactResults then
    LProfile := RadIAResolveCompactionProfile
  else
    LProfile := cpOff;
  LRoot := TJSONObject.Create;
  try
    LRoot.AddPair('schemaVersion', TJSONNumber.Create(1));
    LRoot.AddPair('sessionId', FSessionId);
    LRoot.AddPair('projectId', FProjectId);
    LRoot.AddPair('objective', FObjective);
    LRoot.AddPair('status', RadIAAgentStatusName(FStatus));
    LRoot.AddPair('message', FMessage);
    LRecoveryInput := DetectRecoveryInput;
    if not LRecoveryInput.IsEmpty then
      LRoot.AddPair('recoveryInput', LRecoveryInput);
    LRoot.AddPair('planApproved', TJSONBool.Create(FPlanApproved));
    if HasValidPlan then
      LRoot.AddPair(
        'plan',
        TJSONObject.ParseJSONValue(FPlanJson)
      )
    else
      LRoot.AddPair('plan', TJSONArray.Create);
    LRoot.AddPair('maxSteps', TJSONNumber.Create(FLimits.MaxSteps));
    LRoot.AddPair(
      'maxRepeatedCalls',
      TJSONNumber.Create(FLimits.MaxRepeatedCalls)
    );
    LRoot.AddPair(
      'maxDurationMilliseconds',
      TJSONNumber.Create(FLimits.MaxDurationMilliseconds)
    );
    LRoot.AddPair(
      'maxTotalTokens',
      TJSONNumber.Create(FLimits.MaxTotalTokens)
    );
    LRoot.AddPair(
      'maxEstimatedCostMicros',
      TJSONNumber.Create(FLimits.MaxEstimatedCostMicros)
    );
    LRoot.AddPair(
      'maxDecisionContextCharacters',
      TJSONNumber.Create(FLimits.MaxDecisionContextCharacters)
    );
    LContractJson := TJSONObject.Create;
    LContractJson.AddPair(
      'maxFiles',
      TJSONNumber.Create(FExecutionContract.MaxFiles)
    );
    LContractJson.AddPair(
      'maxOperations',
      TJSONNumber.Create(FExecutionContract.MaxOperations)
    );
    LContractJson.AddPair(
      'summaryEverySteps',
      TJSONNumber.Create(FExecutionContract.SummaryEverySteps)
    );
    LContractJson.AddPair(
      'requireBuild',
      TJSONBool.Create(FExecutionContract.RequireBuild)
    );
    LContractJson.AddPair(
      'requireTests',
      TJSONBool.Create(FExecutionContract.RequireTests)
    );
    LContractJson.AddPair(
      'completionCriteria',
      FExecutionContract.CompletionCriteria
    );
    LRoot.AddPair('executionContract', LContractJson);
    LRoot.AddPair('periodicSummary', FPeriodicSummary);
    LRoot.AddPair(
      'elapsedMilliseconds',
      TJSONNumber.Create(ElapsedMilliseconds)
    );
    LRoot.AddPair(
      'promptTokens',
      TJSONNumber.Create(EffectivePromptTokens)
    );
    LRoot.AddPair(
      'completionTokens',
      TJSONNumber.Create(EffectiveCompletionTokens)
    );
    LRoot.AddPair(
      'totalTokens',
      TJSONNumber.Create(EffectiveTotalTokens)
    );
    LRoot.AddPair(
      'estimatedCostMicros',
      TJSONNumber.Create(EffectiveEstimatedCostMicros)
    );
    LRoot.AddPair(
      'pricingConfigured',
      TJSONBool.Create(
        Assigned(FUsageProvider) and
        FUsageProvider.GetPricingConfigured
      )
    );
    LRoot.AddPair('validation', BuildValidationJson);
    if FBuildingDecisionContext then
      LRoot.AddPair('evidenceMemory', BuildEvidenceMemory);
    if FStatus in [asCompleted, asFailed, asCancelled] then
      LRoot.AddPair('finalReport', BuildFinalReportJson);
    LStepArray := BuildStepsJson(ACompactResults, LProfile, LMetrics);
    LRoot.AddPair('steps', LStepArray);
    if ACompactResults then
    begin
      LMetricsJson := TJSONObject.Create;
      LMetricsJson.AddPair('profile', RadIACompactionProfileName(LProfile));
      LMetricsJson.AddPair(
        'appliedCount',
        TJSONNumber.Create(LMetrics.AppliedCount)
      );
      LMetricsJson.AddPair(
        'originalCharacters',
        TJSONNumber.Create(LMetrics.OriginalCharacters)
      );
      LMetricsJson.AddPair(
        'compactedCharacters',
        TJSONNumber.Create(LMetrics.CompactedCharacters)
      );
      LMetricsJson.AddPair(
        'durationMicroseconds',
        TJSONNumber.Create(LMetrics.DurationMicroseconds)
      );
      LMetricsJson.AddPair(
        'maximumContextCharacters',
        TJSONNumber.Create(FLimits.MaxDecisionContextCharacters)
      );
      if LMetrics.RecoverableCount > 0 then
      begin
        LMetricsJson.AddPair('historyRule', 'context-budget');
        LMetricsJson.AddPair('fullResultAvailable', TJSONBool.Create(True));
        LMetricsJson.AddPair('recoveryTool', 'GetToolResultRange');
      end;
      LRoot.AddPair('resultCompactionMetrics', LMetricsJson);
    end;
    Result := LRoot.ToJSON;
  finally
    LRoot.Free;
  end;
end;

procedure TRadIAAgentRuntime.ChangeStatus(
  const AStatus: TRadIAAgentStatus;
  const AMessage: string;
  const AStopReason: string
);
begin
  if (AStatus <> asRunning) and (FRunStartedTimestamp > 0) then
  begin
    FElapsedBeforeRunMilliseconds := ElapsedMilliseconds;
    FRunStartedTimestamp := 0;
  end;
  FStatus := AStatus;
  FMessage := AMessage;
  FStopReason := AStopReason;
  NotifyAndCheckpoint;
end;

function TRadIAAgentRuntime.BuildFinalReportJson: TJSONObject;
var
  LValidation: TRadIAAgentValidationState;
begin
  LValidation := AnalyzeValidationState;
  Result := TJSONObject.Create;
  Result.AddPair('status', RadIAAgentStatusName(FStatus));
  Result.AddPair('message', FMessage);
  Result.AddPair('stepCount', TJSONNumber.Create(FSteps.Count));
  Result.AddPair(
    'operationCount',
    TJSONNumber.Create(CountMutationOperations)
  );
  Result.AddPair('affectedFileCount', TJSONNumber.Create(CountAffectedFiles));
  Result.AddPair('buildPassed', TJSONBool.Create(LValidation.BuildPassed));
  Result.AddPair('testsRun', TJSONBool.Create(LValidation.TestsRun));
  Result.AddPair('testsPassed', TJSONBool.Create(LValidation.TestsPassed));
  Result.AddPair('testTotal', TJSONNumber.Create(LValidation.TestTotal));
  Result.AddPair('testFailed', TJSONNumber.Create(LValidation.TestFailed));
  Result.AddPair('testErrors', TJSONNumber.Create(LValidation.TestErrors));
  Result.AddPair('pendingItems', TJSONArray.Create);
end;

function TRadIAAgentRuntime.CheckExecutionContract: Boolean;
begin
  Result := False;
  if CountAffectedFiles > FExecutionContract.MaxFiles then
  begin
    ChangeStatus(
      asPaused,
      'Agent paused after reaching the execution contract file limit.'
    );
    Exit;
  end;
  if CountMutationOperations > FExecutionContract.MaxOperations then
  begin
    ChangeStatus(
      asPaused,
      'Agent paused after reaching the execution contract operation limit.'
    );
    Exit;
  end;
  Result := True;
end;

function TRadIAAgentRuntime.CountAffectedFiles: Integer;
var
  LFileName: string;
  LFiles: TList<string>;
  LStep: TRadIAAgentStep;
begin
  LFiles := TList<string>.Create;
  try
    for LStep in FSteps do
      for LFileName in LStep.AffectedFiles do
        AddUniqueFilePath(LFileName, LFiles);
    Result := 0;
    for LFileName in LFiles do
      Inc(Result);
  finally
    LFiles.Free;
  end;
end;

function TRadIAAgentRuntime.CountMutationOperations: Integer;
var
  LStep: TRadIAAgentStep;
begin
  Result := 0;
  for LStep in FSteps do
    if LStep.Mutation then
      Inc(Result);
end;

function TRadIAAgentRuntime.WouldExceedFileLimit(
  const ADecision: TRadIAAgentDecision
): Boolean;
var
  LFileName: string;
  LFiles: TList<string>;
  LStep: TRadIAAgentStep;
begin
  LFiles := TList<string>.Create;
  try
    for LStep in FSteps do
      for LFileName in LStep.AffectedFiles do
        AddUniqueFilePath(LFileName, LFiles);
    for LFileName in ExtractAffectedFiles(
      ADecision.ArgumentsJson,
      ''
    ) do
      AddUniqueFilePath(LFileName, LFiles);
    Result := LFiles.Count > FExecutionContract.MaxFiles;
  finally
    LFiles.Free;
  end;
end;

function TRadIAAgentRuntime.IsAmbiguityError(
  const AErrorCode: string
): Boolean;
begin
  Result := SameText(AErrorCode, 'ambiguous_original') or
    SameText(AErrorCode, 'invalid_request') or
    SameText(AErrorCode, 'precondition_failed') or
    SameText(AErrorCode, 'conflict');
end;

procedure TRadIAAgentRuntime.UpdatePeriodicSummary;
begin
  if (FSteps.Count = 0) or
    ((FSteps.Count mod FExecutionContract.SummaryEverySteps) <> 0) then
    Exit;
  FPeriodicSummary := Format(
    '%d steps, %d mutation operations, %d affected files; latest tool: %s.',
    [
      FSteps.Count,
      CountMutationOperations,
      CountAffectedFiles,
      FSteps.Last.ToolName
    ]
  );
end;

function TRadIAAgentRuntime.CheckBudgets: Boolean;
begin
  Result := False;
  if ElapsedMilliseconds >= FLimits.MaxDurationMilliseconds then
  begin
    ChangeStatus(
      asFailed,
      'Agent stopped after reaching the configured duration limit.'
    );
    Exit;
  end;
  if (FLimits.MaxTotalTokens > 0) and
    (EffectiveTotalTokens >= FLimits.MaxTotalTokens) then
  begin
    ChangeStatus(
      asFailed,
      'Agent stopped after reaching the configured local run token budget.'
    );
    Exit;
  end;
  if FLimits.MaxEstimatedCostMicros > 0 then
  begin
    if not Assigned(FUsageProvider) or
      not FUsageProvider.GetPricingConfigured then
    begin
      ChangeStatus(
        asFailed,
        'Agent cost budget requires pricing for the active provider and model.'
      );
      Exit;
    end;
    if EffectiveEstimatedCostMicros >=
      FLimits.MaxEstimatedCostMicros then
    begin
      ChangeStatus(
        asFailed,
        'Agent stopped after reaching the configured cost limit.'
      );
      Exit;
    end;
  end;
  Result := True;
end;

function TRadIAAgentRuntime.EffectiveEstimatedCostMicros: Int64;
begin
  Result := FEstimatedCostMicrosBeforeRun;
  if Assigned(FUsageProvider) then
    Result := Max(
      Result,
      FUsageProvider.GetEstimatedCostMicros
    );
end;

function TRadIAAgentRuntime.EffectiveCompletionTokens: Integer;
begin
  Result := FCompletionTokensBeforeRun;
  if Assigned(FUsageProvider) then
    Result := Max(Result, FUsageProvider.GetCompletionTokens);
end;

function TRadIAAgentRuntime.EffectivePromptTokens: Integer;
begin
  Result := FPromptTokensBeforeRun;
  if Assigned(FUsageProvider) then
    Result := Max(Result, FUsageProvider.GetPromptTokens);
end;

function TRadIAAgentRuntime.EffectiveTotalTokens: Integer;
begin
  Result := EffectivePromptTokens + EffectiveCompletionTokens;
end;

function TRadIAAgentRuntime.CheckRepeatedCall(
  const ADecision: TRadIAAgentDecision
): Boolean;
var
  LAllowedRepeatedCalls: Integer;
  LSignature: string;
begin
  LSignature := BuildCallSignature(ADecision);
  if LSignature = FLastCallSignature then
  begin
    Inc(FRepeatedCallCount);
    Inc(FRepeatedDecisionCount);
  end
  else
  begin
    FLastCallSignature := LSignature;
    FRepeatedCallCount := 1;
  end;
  LAllowedRepeatedCalls := FLimits.MaxRepeatedCalls;
  if SameText(ADecision.ToolName, 'GetToolResultRange') then
    LAllowedRepeatedCalls := 1;
  Result := FRepeatedCallCount <= LAllowedRepeatedCalls;
end;

function TRadIAAgentRuntime.TryRecoverCompletedArtifactRangeRepeat(
  const ADecision: TRadIAAgentDecision
): Boolean;
var
  LLastStep: TRadIAAgentStep;
  LRecoveryResult: TRadIAToolResult;
  LRoot: TJSONObject;
begin
  Result := False;
  if not SameText(ADecision.ToolName, 'GetToolResultRange') or
    (FSteps.Count = 0) then
    Exit;
  LLastStep := FSteps.Last;
  if not LLastStep.Success or
    not SameText(LLastStep.ToolName, ADecision.ToolName) or
    (BuildCallSignature(ADecision) <> FLastCallSignature) then
    Exit;
  LRoot := TJSONObject.ParseJSONValue(LLastStep.ResultJson) as TJSONObject;
  if not Assigned(LRoot) then
    Exit;
  try
    if LRoot.GetValue<Boolean>('hasMore', True) then
      Exit;
  finally
    LRoot.Free;
  end;
  LRecoveryResult := TRadIAToolResult.Failed(
    'artifact_range_already_complete',
    'The requested artifact range is already fully available in the ' +
      'decision context. Do not request it again. Continue with the next ' +
      'functional validation step.'
  );
  AddToolStep(
    ADecision,
    TGUID.NewGuid.ToString,
    LRecoveryResult,
    ElapsedMilliseconds,
    0,
    False
  );
  Inc(FSuppressedToolCallCount);
  Inc(FRecoveredRepeatCount);
  FRepeatedCallCount := 1;
  UpdatePeriodicSummary;
  NotifyAndCheckpoint;
  Result := True;
end;

function TRadIAAgentRuntime.TryReuseSuccessfulRepeat(
  const ADecision: TRadIAAgentDecision
): Boolean;
var
  LRecoveryResult: TRadIAToolResult;
begin
  Result := False;
  if FReplayOfStepIndex <> 0 then
    Exit;
  if (FLimits.MaxRepeatedCalls <= 1) or (FSteps.Count = 0) then
    Exit;
  if not HasReusableRead(ADecision) and
    (not FSteps.Last.Success or
     (BuildCallSignature(ADecision) <> FLastCallSignature)) then
    Exit;
  LRecoveryResult := TRadIAToolResult.Failed(
    'successful_result_already_available',
    'An equivalent tool call already succeeded and its evidence is available. ' +
      'Reuse that evidence and continue with the next unmet requirement.'
  );
  AddToolStep(
    ADecision,
    TGUID.NewGuid.ToString,
    LRecoveryResult,
    ElapsedMilliseconds,
    0,
    False
  );
  Inc(FSuppressedToolCallCount);
  Inc(FRepeatedDecisionCount);
  Inc(FRecoveredRepeatCount);
  FRepeatedCallCount := FLimits.MaxRepeatedCalls;
  UpdatePeriodicSummary;
  NotifyAndCheckpoint;
  Result := True;
end;

function TRadIAAgentRuntime.CanContinueLoop: Boolean;
begin
  Result := False;
  if not CheckBudgets then
    Exit;
  if not CheckExecutionContract then
    Exit;
  if TInterlocked.CompareExchange(FCancelRequested, 0, 0) <> 0 then
  begin
    ChangeStatus(asCancelled, 'Agent run was cancelled.');
    Exit;
  end;
  if TInterlocked.CompareExchange(FPauseRequested, 0, 0) <> 0 then
  begin
    ChangeStatus(asPaused, 'Agent run was paused.');
    Exit;
  end;
  if (FSteps.Count > 0) and
    ((FSteps.Count mod FLimits.MaxSteps) = 0) and
    not HasRecentStepProgress then
  begin
    ChangeStatus(
      asFailed,
      'Agent stopped after a full step window without new tool progress.'
    );
    Exit;
  end;
  Result := True;
end;

function TRadIAAgentRuntime.HasRecentStepProgress: Boolean;
var
  LIndex: Integer;
  LWindowStart: NativeInt;
begin
  Result := False;
  LWindowStart := FSteps.Count - FLimits.MaxSteps;
  if LWindowStart < 0 then
    LWindowStart := 0;
  for LIndex := FSteps.Count - 1 downto LWindowStart do
  begin
    if IsNovelSuccessfulStep(LIndex) then
      Exit(True);
  end;
end;

function TRadIAAgentRuntime.IsNovelSuccessfulStep(
  const AIndex: NativeInt
): Boolean;
var
  LCurrentStep: TRadIAAgentStep;
  LFingerprint: string;
  LIndex: NativeInt;
  LPriorStep: TRadIAAgentStep;
begin
  Result := False;
  LCurrentStep := FSteps[AIndex];
  if not LCurrentStep.Success then
    Exit;
  LFingerprint := StepProgressFingerprint(LCurrentStep);
  if LFingerprint = '' then
    Exit;
  for LIndex := 0 to AIndex - 1 do
  begin
    LPriorStep := FSteps[LIndex];
    if not LPriorStep.Success or
      not SameText(LPriorStep.ToolName, LCurrentStep.ToolName) then
      Continue;
    if (StepProgressFingerprint(LPriorStep) = LFingerprint) and
      (not LCurrentStep.Mutation or
       (LPriorStep.ArgumentsJson = LCurrentStep.ArgumentsJson)) then
      Exit;
  end;
  Result := True;
end;

function TRadIAAgentRuntime.StepProgressFingerprint(
  const AStep: TRadIAAgentStep
): string;
var
  LBuild: TJSONObject;
  LValue: TJSONValue;
begin
  if SameText(AStep.ToolName, 'SearchProjectKnowledge') then
    Exit(AgentKnowledgeProgressFingerprint(AStep.ResultJson));
  if IndexText(AStep.ToolName, [
    'GetIDEState', 'GetBuildStatus', 'GetDebuggerState',
    'GetRuntimeScenarioStatus', 'GetKnowledgeStatus'
  ]) >= 0 then
    Exit('');
  if SameText(AStep.ToolName, 'BuildProject') then
  begin
    LValue := TJSONObject.ParseJSONValue(AStep.ResultJson);
    try
      if LValue is TJSONObject then
      begin
        LBuild := TJSONObject(LValue);
        if not LBuild.GetValue<Boolean>('success', AStep.Success) then
          Exit('');
        Exit(
          'build:' + LBuild.GetValue<string>('status', '') + #10 +
          LBuild.GetValue<string>('projectFile', '') + #10 +
          LBuild.GetValue<string>('configuration', '') + #10 +
          LBuild.GetValue<string>('platform', '')
        );
      end;
    finally
      LValue.Free;
    end;
  end;
  Result := 'result:' + AStep.ResultArtifactHash;
  if AStep.ResultArtifactHash = '' then
    Result := 'result:' + AStep.ResultJson;
end;

function TRadIAAgentRuntime.ExecuteDecision(
  const ADecision: TRadIAAgentDecision
): Boolean;
begin
  Result := False;
  case ADecision.Kind of
    adPlan:
      HandlePlanDecision(ADecision);
    adToolCall:
      if not FPlanApproved or not HasValidPlan then
        ChangeStatus(
          asFailed,
          'Agent must present an approved plan before calling tools.'
        )
      else
        Result := ExecuteToolDecision(ADecision);
    adComplete:
      HandleCompletionDecision(ADecision);
    adFail:
      ChangeStatus(asFailed, ADecision.Message, 'agentReportedFailure');
  else
    ChangeStatus(
      asFailed,
      'Agent returned an unsupported decision.',
      'unsupportedDecision'
    );
  end;
end;

procedure TRadIAAgentRuntime.ExecuteNextDecision;
var
  LDecision: TRadIAAgentDecision;
  LDecisionStartedTimestamp: Int64;
begin
  try
    Inc(FDecisionCount);
    LDecisionStartedTimestamp := TStopwatch.GetTimeStamp;
    try
      LDecision := FDecisionProvider.NextDecision(BuildDecisionContextJson);
    finally
      if FDecisionCount = 1 then
        FFirstDecisionDurationMilliseconds := Max(
          0,
          Round(
            (TStopwatch.GetTimeStamp - LDecisionStartedTimestamp) *
            1000 / TStopwatch.Frequency
          )
        );
    end;
    if CheckBudgets then
      ExecuteDecision(LDecision);
  except
    on E: Exception do
      HandleDecisionException(E.Message);
  end;
end;

function TRadIAAgentRuntime.ExecuteLoop: TRadIAAgentRunResult;
var
  LInitialElapsedMilliseconds: Int64;
  LInitialSuppressedToolCallCount: Integer;
  LInitialToolCallCount: Integer;
begin
  LInitialElapsedMilliseconds := ElapsedMilliseconds;
  LInitialToolCallCount := FToolCallCount;
  LInitialSuppressedToolCallCount := FSuppressedToolCallCount;
  ChangeStatus(asRunning, 'Agent run started.');
  while FStatus = asRunning do
  begin
    if not CanContinueLoop then
      Break;
    ExecuteNextDecision;
  end;

  Result := TRadIAAgentRunResult.Create(
    FStatus,
    FMessage,
    FSteps.Count,
    DetectRecoveryInput
  );
  LogRunSummary(
    LInitialToolCallCount,
    LInitialSuppressedToolCallCount,
    LInitialElapsedMilliseconds
  );
end;

function TRadIAAgentRuntime.DetectRecoveryInput: string;
var
  LIndex: Integer;
  LStep: TRadIAAgentStep;
begin
  Result := '';
  if FStatus <> asFailed then
    Exit;
  for LIndex := FSteps.Count - 1 downto 0 do
  begin
    LStep := FSteps[LIndex];
    if SameText(LStep.ToolName, 'CreateProjectFromTemplate') and
      LStep.Success then
      Exit;
    if SameText(LStep.ToolName, 'CreateProjectFromTemplate') and
      (ContainsText(LStep.ErrorMessage, 'directory already exists') or
       ContainsText(LStep.ErrorMessage, 'destination folder must be empty') or
       ContainsText(LStep.ErrorMessage, 'destination points to an existing file') or
       SameText(LStep.ErrorCode, 'target_exists')) then
      Exit('destination');
  end;
end;

procedure TRadIAAgentRuntime.HandleCompletionDecision(
  const ADecision: TRadIAAgentDecision
);
begin
  if ValidationAllowsCompletion(FMessage) then
  begin
    ChangeStatus(asCompleted, ADecision.Message);
    Exit;
  end;
  Inc(FValidationRejectionCount);
  if FValidationRejectionCount >= 3 then
    ChangeStatus(
      asFailed,
      'Agent repeatedly attempted to finish without validation.'
    )
  else
    ChangeStatus(asRunning, FMessage);
end;

procedure TRadIAAgentRuntime.HandleDecisionException(
  const AMessage: string
);
begin
  if TInterlocked.CompareExchange(FCancelRequested, 0, 0) <> 0 then
    ChangeStatus(asCancelled, 'Agent run was cancelled.')
  else if TInterlocked.CompareExchange(FPauseRequested, 0, 0) <> 0 then
    ChangeStatus(asPaused, 'Agent run was paused.')
  else
    ChangeStatus(
      asFailed,
      'Agent decision failed: ' + AMessage,
      'decisionFailure'
    );
end;

procedure TRadIAAgentRuntime.HandlePlanDecision(
  const ADecision: TRadIAAgentDecision
);
begin
  if FPlanApproved or HasValidPlan then
  begin
    ChangeStatus(
      asFailed,
      'Agent returned more than one plan.',
      'planFailure'
    );
    Exit;
  end;
  FPlanJson := ADecision.PlanJson;
  if not HasValidPlan then
    ChangeStatus(
      asFailed,
      'Agent returned an invalid plan.',
      'planFailure'
    )
  else
    ChangeStatus(asAwaitingApproval, ADecision.Message);
end;

function TRadIAAgentRuntime.ElapsedMilliseconds: Int64;
var
  LCurrentRunMilliseconds: Int64;
begin
  LCurrentRunMilliseconds := 0;
  if FRunStartedTimestamp > 0 then
    LCurrentRunMilliseconds := Round(
      (TStopwatch.GetTimeStamp - FRunStartedTimestamp) *
      1000 / TStopwatch.Frequency
    );
  Result := FElapsedBeforeRunMilliseconds + LCurrentRunMilliseconds;
end;

procedure TRadIAAgentRuntime.LogRunSummary(
  const AInitialToolCallCount: Integer;
  const AInitialSuppressedToolCallCount: Integer;
  const AInitialElapsedMilliseconds: Int64
);
var
  LEvent: TJSONObject;
  LUsageStatus: string;
begin
  LUsageStatus := 'unknown';
  if Assigned(FUsageProvider) and
    ((EffectivePromptTokens > 0) or (EffectiveCompletionTokens > 0)) then
    LUsageStatus := 'reported';
  try
    LEvent := TJSONObject.Create;
    try
      LEvent.AddPair('schemaVersion', TJSONNumber.Create(1));
      LEvent.AddPair('event', 'agentRunSummary');
      LEvent.AddPair(
        'runId',
        Copy(THashSHA2.GetHashString(FSessionId), 1, 16)
      );
      LEvent.AddPair('status', RadIAAgentStatusName(FStatus));
      LEvent.AddPair('stopReason', RunStopReason);
      LEvent.AddPair('decisionCount', TJSONNumber.Create(FDecisionCount));
      LEvent.AddPair(
        'firstDecisionDurationMilliseconds',
        TJSONNumber.Create(Max(0, FFirstDecisionDurationMilliseconds))
      );
      LEvent.AddPair(
        'toolCallCount',
        TJSONNumber.Create(Max(0, FToolCallCount - AInitialToolCallCount))
      );
      LEvent.AddPair(
        'suppressedToolCallCount',
        TJSONNumber.Create(
          Max(
            0,
            FSuppressedToolCallCount - AInitialSuppressedToolCallCount
          )
        )
      );
      LEvent.AddPair('toolFailureCount', TJSONNumber.Create(FToolFailureCount));
      LEvent.AddPair(
        'repeatedDecisionCount',
        TJSONNumber.Create(FRepeatedDecisionCount)
      );
      LEvent.AddPair(
        'recoveredRepeatCount',
        TJSONNumber.Create(FRecoveredRepeatCount)
      );
      LEvent.AddPair(
        'validationRejectionCount',
        TJSONNumber.Create(FValidationRejectionCount)
      );
      LEvent.AddPair(
        'durationMilliseconds',
        TJSONNumber.Create(
          Max(0, ElapsedMilliseconds - AInitialElapsedMilliseconds)
        )
      );
      LEvent.AddPair('usageStatus', LUsageStatus);
      LEvent.AddPair(
        'promptTokens',
        TJSONNumber.Create(EffectivePromptTokens)
      );
      LEvent.AddPair(
        'completionTokens',
        TJSONNumber.Create(EffectiveCompletionTokens)
      );
      TLogger.Log(LEvent.ToJSON, 'AgentMetrics');
    finally
      LEvent.Free;
    end;
  except
    OutputDebugString(PChar('RadIA agent run metrics logging failed.'));
  end;
end;

function TRadIAAgentRuntime.RunStopReason: string;
begin
  if FStopReason <> '' then
    Exit(FStopReason);
  case FStatus of
    asAwaitingApproval:
      Exit('awaitingApproval');
    asCompleted:
      Exit('completed');
    asCancelled:
      Exit('cancelled');
    asPaused:
      Exit(PausedStopReason);
    asFailed:
      Exit(FailedStopReason);
  end;
  Result := 'unknown';
end;

function TRadIAAgentRuntime.FailedStopReason: string;
begin
  if ContainsText(FMessage, 'duration limit') then
    Exit('durationLimit');
  if ContainsText(FMessage, 'token budget') then
    Exit('tokenBudget');
  if ContainsText(FMessage, 'cost limit') or
    ContainsText(FMessage, 'requires pricing') then
    Exit('costBudget');
  if ContainsText(FMessage, 'same tool call repeated') then
    Exit('repeatedToolCall');
  if ContainsText(FMessage, 'step window') then
    Exit('stepWindowWithoutProgress');
  if ContainsText(FMessage, 'without validation') then
    Exit('validationRejected');
  if ContainsText(FMessage, 'decision failed') then
    Exit('decisionFailure');
  if ContainsText(FMessage, 'plan') then
    Exit('planFailure');
  Result := 'failed';
end;

function TRadIAAgentRuntime.PausedStopReason: string;
begin
  if ContainsText(FMessage, 'clarification') then
    Exit('clarification');
  if ContainsText(FMessage, 'operation limit') then
    Exit('operationLimit');
  if ContainsText(FMessage, 'file limit') then
    Exit('fileLimit');
  Result := 'paused';
end;

function TRadIAAgentRuntime.CheckSelectedTool(const AToolName: string): Boolean;
begin
  Result := False;
  if Trim(AToolName) = '' then
  begin
    ChangeStatus(
      asFailed,
      'Agent selected an empty tool name.',
      'emptyToolName'
    );
    Exit;
  end;
  if (SameText(AToolName, 'SaveActiveFile') or
      SameText(AToolName, 'SaveTaskFiles') or
      (SameText(AToolName, 'BuildProject') and not FExecutionContract.RequireBuild)) and
    TRadIAAgentExecutionContract.IsEditorOnlyObjective(FObjective) then
  begin
    ChangeStatus(asFailed, 'Disk persistence or build is prohibited by the editor-only objective.',
      'persistenceProhibited');
    Exit;
  end;
  Result := True;
end;

function TRadIAAgentRuntime.ExecuteSelectedTool(const ARequest: TRadIAToolRequest;
  out AExecuted: Boolean): TRadIAToolResult;
begin
  AExecuted := not (SameText(ARequest.ToolName, 'BuildProject') and HasUnsavedTaskPatch);
  if AExecuted then
  begin
    Inc(FToolCallCount);
    Exit(FToolExecutor.Execute(ARequest));
  end;
  Inc(FSuppressedToolCallCount);
  Result := TRadIAToolResult.Failed('unsaved_task_buffers',
    'Save changed task buffers at their expected revisions before building. Use SaveTaskFiles for ' +
    'multiple files or pinned SaveActiveFile for the active file; do not repeat patches or discovery.');
end;

function TRadIAAgentRuntime.ExecuteToolDecision(
  const ADecision: TRadIAAgentDecision
): Boolean;
var
  LCorrelationId: string;
  LDurationMilliseconds: Int64;
  LRequest: TRadIAToolRequest;
  LResult: TRadIAToolResult;
  LStartedElapsedMilliseconds: Int64;
  LExecuted: Boolean;
  LDecision: TRadIAAgentDecision;
  LRequestedArguments: string;
begin
  Result := False;
  LDecision := NormalizeTaskSaveDecision(ADecision, LRequestedArguments);
  if not CheckSelectedTool(ADecision.ToolName) then
    Exit;
  if TryRecoverCompletedArtifactRangeRepeat(ADecision) then
    Exit(True);
  if TryReuseSuccessfulRepeat(ADecision) then
    Exit(True);
  if not CheckRepeatedCall(ADecision) then
  begin
    ChangeStatus(
      asFailed,
      'Agent stopped because the same tool call repeated too many times.'
    );
    Exit;
  end;
  if IsMutationTool(ADecision.ToolName) and
    (CountMutationOperations >= FExecutionContract.MaxOperations) then
  begin
    ChangeStatus(
      asPaused,
      'Agent paused before exceeding the execution contract operation limit.'
    );
    Exit;
  end;
  if IsMutationTool(ADecision.ToolName) and
    WouldExceedFileLimit(ADecision) then
  begin
    ChangeStatus(
      asPaused,
      'Agent paused before exceeding the execution contract file limit.'
    );
    Exit;
  end;

  LCorrelationId := TGUID.NewGuid.ToString;
  LRequest := TRadIAToolRequest.Create(
    ADecision.ToolName,
    LDecision.ArgumentsJson,
    LCorrelationId,
    'chat-agent',
    FSessionId,
    FProjectId,
    'workspace'
  ).WithCancellation(FCancellationToken);
  LStartedElapsedMilliseconds := ElapsedMilliseconds;
  LResult := ExecuteSelectedTool(LRequest, LExecuted);
  LDurationMilliseconds := ElapsedMilliseconds -
    LStartedElapsedMilliseconds;
  AddToolStep(
    LDecision,
    LCorrelationId,
    LResult,
    LStartedElapsedMilliseconds,
    LDurationMilliseconds,
    LExecuted,
    LRequestedArguments
  );
  UpdatePeriodicSummary;
  if not LResult.Success and IsAmbiguityError(LResult.ErrorCode) then
  begin
    ChangeStatus(
      asPaused,
      'Agent paused because the tool result requires clarification: ' +
        LResult.ErrorCode + '.'
    );
    Exit(True);
  end;
  if not CheckExecutionContract then
    Exit(True);
  if TryCompleteToolResult(ADecision, LResult.Success) then
    Exit(True);
  if TryCompleteValidatedProjectCreation(ADecision.ToolName) then
    Exit(True);
  NotifyAndCheckpoint;
  Result := True;
end;

function TRadIAAgentRuntime.TryCompleteToolResult(const ADecision: TRadIAAgentDecision;
  const ASucceeded: Boolean): Boolean;
var
  LValidationMessage: string;
begin
  Result := False;
  if not ASucceeded or (FStatus <> asRunning) or (ADecision.CompletionMessage = '') then
    Exit;
  if (TInterlocked.CompareExchange(FCancelRequested, 0, 0) <> 0) or
    (TInterlocked.CompareExchange(FPauseRequested, 0, 0) <> 0) then
    Exit;
  if IndexText(ADecision.ToolName, ['BuildProject', 'ApplyPatch', 'ApplyMultiFilePatch']) < 0 then
    Exit;
  if not ValidationAllowsCompletion(LValidationMessage) then
    Exit;
  ChangeStatus(asCompleted, ADecision.CompletionMessage);
  Result := True;
end;

function TRadIAAgentRuntime.TryCompleteValidatedProjectCreation(
  const AToolName: string
): Boolean;
var
  LValidationMessage: string;
begin
  Result := False;
  if not SameText(AToolName, 'BuildProject') or
    not IsProjectCreationObjective then
    Exit;
  if ProjectCreationHasRequestedTestsOrCoverage then
    Exit;
  if not ValidationAllowsCompletion(LValidationMessage) then
    Exit;

  ChangeStatus(
    asCompleted,
    'The requested project was created, opened in Delphi, and built successfully.'
  );
  Result := True;
end;

procedure TRadIAAgentRuntime.AddUniqueFilePath(
  const APath: string;
  const APaths: TList<string>
);
const
  MAX_AFFECTED_FILES = 100;
  MAX_FILE_PATH_LENGTH = 1024;
var
  LExisting: string;
  LPath: string;
begin
  if APaths.Count >= MAX_AFFECTED_FILES then
    Exit;
  LPath := Trim(APath);
  if (LPath = '') or (Length(LPath) > MAX_FILE_PATH_LENGTH) then
    Exit;
  for LExisting in APaths do
  begin
    if SameText(LExisting, LPath) then
      Exit;
  end;
  APaths.Add(LPath);
end;

procedure TRadIAAgentRuntime.CollectFilePaths(
  const AValue: TJSONValue;
  const AKey: string;
  const APaths: TList<string>
);
var
  LArray: TJSONArray;
  LIndex: Integer;
  LObject: TJSONObject;
  LPair: TJSONPair;
begin
  if not Assigned(AValue) then
    Exit;
  if (AValue is TJSONString) and IsFilePathKey(AKey) then
  begin
    AddUniqueFilePath(TJSONString(AValue).Value, APaths);
    Exit;
  end;
  if AValue is TJSONArray then
  begin
    LArray := TJSONArray(AValue);
    for LIndex := 0 to LArray.Count - 1 do
      CollectFilePaths(LArray[LIndex], AKey, APaths);
    Exit;
  end;
  if not (AValue is TJSONObject) then
    Exit;
  LObject := TJSONObject(AValue);
  for LIndex := 0 to LObject.Count - 1 do
  begin
    LPair := LObject.Pairs[LIndex];
    CollectFilePaths(
      LPair.JsonValue,
      LPair.JsonString.Value,
      APaths
    );
  end;
end;

function TRadIAAgentRuntime.ExtractAffectedFiles(
  const AArgumentsJson: string;
  const AResultJson: string
): TArray<string>;
var
  LPaths: TList<string>;
  LValue: TJSONValue;
begin
  LPaths := TList<string>.Create;
  try
    LValue := TJSONObject.ParseJSONValue(AArgumentsJson);
    try
      CollectFilePaths(LValue, '', LPaths);
    finally
      LValue.Free;
    end;
    LValue := TJSONObject.ParseJSONValue(AResultJson);
    try
      CollectFilePaths(LValue, '', LPaths);
    finally
      LValue.Free;
    end;
    Result := LPaths.ToArray;
  finally
    LPaths.Free;
  end;
end;

function TRadIAAgentRuntime.IsFilePathKey(
  const AKey: string
): Boolean;
begin
  Result :=
    SameText(AKey, 'path') or
    SameText(AKey, 'file') or
    SameText(AKey, 'files') or
    SameText(AKey, 'fileName') or
    SameText(AKey, 'filePath') or
    SameText(AKey, 'targetFile') or
    SameText(AKey, 'targetFiles') or
    SameText(AKey, 'projectFile') or
    SameText(AKey, 'changedFiles') or
    SameText(AKey, 'affectedFiles') or
    SameText(AKey, 'createdFiles') or
    SameText(AKey, 'removedFiles');
end;

function AgentStepFileName(const AToolName, AResultJson: string): string;
var
  LValue: TJSONValue;
begin
  Result := '';
  LValue := TJSONObject.ParseJSONValue(AResultJson);
  try
    if LValue is TJSONObject then
      if IndexText(AToolName, ['ApplyPatch', 'RevertPatch', 'ApplyFireDACFix', 'RevertFireDACFix']) >= 0 then
      begin
        if TJSONObject(LValue).GetValue<string>('proposedRevision', '') <> '' then
          Result := TJSONObject(LValue).GetValue<string>('targetFile', '');
      end
      else
        Result := TJSONObject(LValue).GetValue<string>('fileName', '');
  finally
    LValue.Free;
  end;
end;

function RadIABatchSavedFile(const AResultJson, AFileName: string): Boolean;
var
  LRoot: TJSONValue;
  LFiles: TJSONValue;
  LItem: TJSONValue;
begin
  Result := False;
  LRoot := TJSONObject.ParseJSONValue(AResultJson);
  try
    if not (LRoot is TJSONObject) then
      Exit;
    LFiles := TJSONObject(LRoot).GetValue('files');
    if not (LFiles is TJSONArray) then
      Exit;
    for LItem in TJSONArray(LFiles) do
      if (LItem is TJSONObject) and
        TJSONObject(LItem).GetValue<Boolean>('saved', False) and
        SameFileName(TJSONObject(LItem).GetValue<string>('fileName',
          TJSONObject(LItem).GetValue<string>('targetFile', '')), AFileName) then
        Exit(True);
  finally
    LRoot.Free;
  end;
end;

function RadIAObjectFileRevision(const AObject: TJSONObject; const AFileName, AField: string): string;
begin
  Result := '';
  if SameFileName(AObject.GetValue<string>('targetFile',
    AObject.GetValue<string>('fileName', '')), AFileName) then
    Result := AObject.GetValue<string>(AField, '');
end;

function RadIAResultFileRevision(const AResultJson, AFileName, AField: string): string;
var
  LRoot, LFiles, LFile: TJSONValue;
  LRevision: string;
begin
  Result := '';
  LRoot := TJSONObject.ParseJSONValue(AResultJson);
  try
    if not (LRoot is TJSONObject) then
      Exit;
    Result := RadIAObjectFileRevision(TJSONObject(LRoot), AFileName, AField);
    if Result <> '' then
      Exit;
    LFiles := TJSONObject(LRoot).GetValue('files');
    if not (LFiles is TJSONArray) then
      Exit;
    for LFile in TJSONArray(LFiles) do
      if LFile is TJSONObject then
      begin
        LRevision := RadIAObjectFileRevision(TJSONObject(LFile), AFileName, AField);
        if LRevision <> '' then
          Result := LRevision;
      end;
  finally
    LRoot.Free;
  end;
end;

function TRadIAAgentRuntime.HasLaterDifferentRead(const AIndex: Integer;
  const AFileName, ARevision: string): Boolean;
var
  LIndex: Integer;
  LRevision: string;
begin
  for LIndex := FSteps.Count - 1 downto AIndex + 1 do
    if FSteps[LIndex].Success and
      (IndexText(FSteps[LIndex].ToolName, ['GetEditorContent', 'ReadFile']) >= 0) then
    begin
      LRevision := RadIAResultFileRevision(FSteps[LIndex].ResultJson, AFileName, 'revision');
      if LRevision <> '' then
        Exit(not SameText(LRevision, ARevision));
    end;
  Result := False;
end;

function TRadIAAgentRuntime.PendingTaskSaveRevision(const AFileName: string): string;
var
  LIndex: Integer;
  LField, LRevision: string;
begin
  Result := '';
  for LIndex := FSteps.Count - 1 downto 0 do
    if FSteps[LIndex].Success and FSteps[LIndex].Mutation then
    begin
      LField := 'proposedRevision';
      if StartsText('Revert', FSteps[LIndex].ToolName) then
        LField := 'baseRevision';
      LRevision := RadIAResultFileRevision(FSteps[LIndex].ResultJson, AFileName, LField);
      if LRevision = '' then
        Continue;
      if HasLaterPersistence(LIndex, AFileName) or HasLaterDifferentRead(LIndex, AFileName, LRevision) then
        Exit;
      Exit(LRevision);
    end;
end;

function TRadIAAgentRuntime.ResolveTaskSaveRevision(const AFileName, ARequestedRevision: string): string;
var
  LRevision: string;
begin
  Result := ARequestedRevision;
  if (AFileName = '') or (ARequestedRevision = '') or ContainsText(FObjective, ARequestedRevision) then
    Exit;
  LRevision := PendingTaskSaveRevision(AFileName);
  if LRevision <> '' then
    Result := LRevision;
end;

function TRadIAAgentRuntime.NormalizeSingleTaskSave(const AArguments: TJSONObject): Boolean;
var
  LFile, LExpected: TJSONValue;
  LRevision: string;
begin
  Result := False;
  LFile := AArguments.GetValue('fileName');
  LExpected := AArguments.GetValue('expectedRevision');
  if not (LFile is TJSONString) or not (LExpected is TJSONString) then
    Exit;
  LRevision := ResolveTaskSaveRevision(LFile.Value, LExpected.Value);
  if LRevision = LExpected.Value then
    Exit;
  AArguments.RemovePair('expectedRevision').Free;
  AArguments.AddPair('expectedRevision', LRevision);
  Result := True;
end;

function TRadIAAgentRuntime.NormalizeBatchTaskSave(const AArguments: TJSONObject): Boolean;
var
  LFiles, LExpected: TJSONValue;
  LRevisions: TJSONArray;
  LIndex: Integer;
  LRevision: string;
begin
  Result := False;
  LFiles := AArguments.GetValue('fileNames');
  LExpected := AArguments.GetValue('expectedRevisions');
  if not (LFiles is TJSONArray) or not (LExpected is TJSONArray) then
    Exit;
  if (TJSONArray(LFiles).Count <> TJSONArray(LExpected).Count) or
    (TJSONArray(LFiles).Count < 1) or (TJSONArray(LFiles).Count > 16) then
    Exit;
  LRevisions := TJSONArray.Create;
  try
    for LIndex := 0 to TJSONArray(LFiles).Count - 1 do
    begin
      if not (TJSONArray(LFiles)[LIndex] is TJSONString) or
        not (TJSONArray(LExpected)[LIndex] is TJSONString) then
        Exit(False);
      LRevision := ResolveTaskSaveRevision(TJSONArray(LFiles)[LIndex].Value,
        TJSONArray(LExpected)[LIndex].Value);
      Result := Result or (LRevision <> TJSONArray(LExpected)[LIndex].Value);
      LRevisions.Add(LRevision);
    end;
    if not Result then
      Exit;
    AArguments.RemovePair('expectedRevisions').Free;
    AArguments.AddPair('expectedRevisions', LRevisions);
    LRevisions := nil;
  finally
    LRevisions.Free;
  end;
end;

function TRadIAAgentRuntime.NormalizeTaskSaveDecision(const ADecision: TRadIAAgentDecision;
  out ARequestedArguments: string): TRadIAAgentDecision;
var
  LArguments: TJSONValue;
  LChanged: Boolean;
begin
  Result := ADecision;
  ARequestedArguments := '';
  if IndexText(ADecision.ToolName, ['SaveActiveFile', 'SaveTaskFiles']) < 0 then
    Exit;
  LArguments := TJSONObject.ParseJSONValue(ADecision.ArgumentsJson);
  try
    if not (LArguments is TJSONObject) then
      Exit;
    if SameText(ADecision.ToolName, 'SaveActiveFile') then
      LChanged := NormalizeSingleTaskSave(TJSONObject(LArguments))
    else
      LChanged := NormalizeBatchTaskSave(TJSONObject(LArguments));
    if not LChanged then
      Exit;
    ARequestedArguments := ADecision.ArgumentsJson;
    Result := TRadIAAgentDecision.CallToolWithCompletion(ADecision.ToolName,
      LArguments.ToJSON, ADecision.CompletionMessage);
  finally
    LArguments.Free;
  end;
end;

function TRadIAAgentRuntime.HasLaterPersistence(const AIndex: Integer; const AFileName: string): Boolean;
var
  LIndex: Integer;
  LStep: TRadIAAgentStep;
begin
  for LIndex := AIndex + 1 to FSteps.Count - 1 do
  begin
    LStep := FSteps[LIndex];
    if LStep.Success and SameText(LStep.ToolName, 'SaveTaskFiles') and
      RadIABatchSavedFile(LStep.ResultJson, AFileName) then
      Exit(True);
    if LStep.Success and SameText(LStep.ToolName, 'SaveActiveFile') and
      SameFileName(AgentStepFileName(LStep.ToolName, LStep.ResultJson), AFileName) then
      Exit(True);
  end;
  Result := False;
end;

function TRadIAAgentRuntime.HasUnsavedMultiFilePatch(const AIndex: Integer;
  const AResultJson: string): Boolean;
var
  LRoot: TJSONValue;
  LFiles: TJSONValue;
  LFile: TJSONValue;
  LName: string;
begin
  Result := False;
  LRoot := TJSONObject.ParseJSONValue(AResultJson);
  try
    if not (LRoot is TJSONObject) then
      Exit;
    LFiles := TJSONObject(LRoot).GetValue('files');
    if not (LFiles is TJSONArray) then
      Exit;
    for LFile in TJSONArray(LFiles) do
      if LFile is TJSONObject then
      begin
        LName := TJSONObject(LFile).GetValue<string>('targetFile', '');
        if (LName <> '') and not HasLaterPersistence(AIndex, LName) then
          Exit(True);
      end;
  finally
    LRoot.Free;
  end;
end;

function TRadIAAgentRuntime.HasUnsavedTaskPatch: Boolean;
var
  LIndex: Integer;
  LFileName: string;
begin
  for LIndex := 0 to FSteps.Count - 1 do
  begin
    if FSteps[LIndex].Success and
      (IndexText(FSteps[LIndex].ToolName, ['ApplyMultiFilePatch', 'RevertMultiFilePatch']) >= 0) and
      HasUnsavedMultiFilePatch(LIndex, FSteps[LIndex].ResultJson) then
      Exit(True);
    if FSteps[LIndex].Success and (IndexText(FSteps[LIndex].ToolName,
      ['ApplyPatch', 'RevertPatch', 'ApplyFireDACFix', 'RevertFireDACFix']) >= 0) then
    begin
      LFileName := AgentStepFileName(FSteps[LIndex].ToolName, FSteps[LIndex].ResultJson);
      if (LFileName <> '') and not HasLaterPersistence(LIndex, LFileName) then
        Exit(True);
    end;
  end;
  Result := False;
end;

function TRadIAAgentRuntime.IsMutationTool(
  const AToolName: string
): Boolean;
begin
  Result := IndexText(AToolName, [
    'ApplyPatch', 'RevertPatch', 'ApplyMultiFilePatch', 'RevertMultiFilePatch',
    'ApplyDevelopmentTransaction', 'RevertDevelopmentTransaction', 'RevertDevelopmentTransactionStep',
    'CommitProjectFile', 'RemoveProjectFile', 'CommitProjectTemplate',
    'CreateProjectFromTemplate', 'RevertCreatedProject',
    'ApplyDesignerLayout', 'ApplyDesignerProperty', 'AddDesignerComponent',
    'RemoveDesignerComponent', 'ApplyDesignerEvent',
    'ApplyFireDACFix', 'RevertFireDACFix', 'ApplyLegacyMigrationBatch',
    'ApplyComponentLayout', 'RevertComponentLayout', 'ApplyComponentProperty', 'RevertComponentProperty',
    'ApplyFormComponentChange', 'RevertFormComponentChange', 'ApplyFormEventHandler', 'RevertFormEventHandler',
    'ApplyBlockReviews', 'ApplyInlineReviewFix', 'ApplyGeneratedArtifact', 'RevertGeneratedArtifact',
    'ApplyProjectFileChange', 'RevertProjectFileChange',
    'ApplyMemoryInstrumentation', 'RevertMemoryInstrumentation',
    'ApplyRuntimeVclInstrumentation', 'RevertRuntimeVclInstrumentation'
  ]) >= 0;
end;

function TRadIAAgentRuntime.HasSuccessfulToolStep(
  const AToolName: string
): Boolean;
var
  LStep: TRadIAAgentStep;
begin
  for LStep in FSteps do
    if LStep.Success and SameText(LStep.ToolName, AToolName) then
      Exit(True);
  Result := False;
end;

function TRadIAAgentRuntime.HasUnappliedPreparedPatch: Boolean;
var
  LPreparePreviewId: string;
  LPending: TDictionary<string, string>;
  LStep: TRadIAAgentStep;
begin
  LPending := TDictionary<string, string>.Create;
  try
    for LStep in FSteps do
    begin
      if not LStep.Success then
        Continue;
      LPreparePreviewId := '';
      if (IndexText(LStep.ToolName, ['PreparePatch', 'PrepareMultiFilePatch']) >= 0) then
        LPreparePreviewId := GetPreparedPreviewId(LStep.ResultJson)
      else if (IndexText(LStep.ToolName, ['ApplyPatch', 'ApplyMultiFilePatch']) >= 0) then
      begin
        RemoveAppliedPreviews(LStep, LPending);
        Continue;
      end;
      if LPreparePreviewId <> '' then
        LPending.AddOrSetValue(LPreparePreviewId, PreparedPatchIdentity(LStep.ResultJson));
    end;
    Result := LPending.Count > 0;
  finally
    LPending.Free;
  end;
end;

class function TRadIAAgentRuntime.PatchFileIdentity(const AFile: TJSONObject): string;
var
  LIdentity: TJSONArray;
  LTarget, LBase, LProposed: string;
begin
  Result := '';
  LTarget := AFile.GetValue<string>('targetFile', '');
  LBase := AFile.GetValue<string>('baseRevision', '');
  LProposed := AFile.GetValue<string>('proposedRevision', '');
  if (LTarget = '') or (LBase = '') or (LProposed = '') then
    Exit;
  LIdentity := TJSONArray.Create;
  try
    LIdentity.Add(LowerCase(StringReplace(LTarget, '/', '\', [rfReplaceAll])));
    LIdentity.Add(LBase);
    LIdentity.Add(LProposed);
    Result := LIdentity.ToJSON;
  finally
    LIdentity.Free;
  end;
end;

class function TRadIAAgentRuntime.PreparedPatchIdentity(const AResultJson: string): string;
var
  LJson: TJSONObject;
  LFiles: TJSONArray;
  LFile: TJSONValue;
  LIdentity: string;
  LIdentities: TStringList;
begin
  Result := '';
  LJson := TJSONObject.ParseJSONValue(AResultJson) as TJSONObject;
  try
    if not Assigned(LJson) then
      Exit;
    if not LJson.TryGetValue<TJSONArray>('files', LFiles) then
    begin
      LIdentity := PatchFileIdentity(LJson);
      if LIdentity <> '' then
        Result := LIdentity + sLineBreak;
      Exit;
    end;
    LIdentities := TStringList.Create;
    try
      LIdentities.Sorted := True;
      LIdentities.CaseSensitive := True;
      LIdentities.Duplicates := dupAccept;
      for LFile in LFiles do
      begin
        if not (LFile is TJSONObject) then
          Exit;
        LIdentity := PatchFileIdentity(TJSONObject(LFile));
        if (LIdentity = '') or (LIdentities.IndexOf(LIdentity) >= 0) then
          Exit;
        LIdentities.Add(LIdentity);
      end;
      Result := LIdentities.Text;
    finally
      LIdentities.Free;
    end;
  finally
    LJson.Free;
  end;
end;

procedure TRadIAAgentRuntime.RemoveAppliedPreviews(const AStep: TRadIAAgentStep;
  const APending: TDictionary<string, string>);
var
  LPreviewId, LIdentity: string;
  LEntry: TPair<string, string>;
begin
  LPreviewId := GetPreparedPreviewId(AStep.ArgumentsJson);
  if not APending.TryGetValue(LPreviewId, LIdentity) then
    Exit;
  APending.Remove(LPreviewId);
  if LIdentity.Trim = '' then
    Exit;
  // A successful application also satisfies earlier previews of this exact revision transition.
  for LEntry in APending.ToArray do
    if LEntry.Value = LIdentity then
      APending.Remove(LEntry.Key);
end;

function TRadIAAgentRuntime.GetPreparedPreviewId(
  const AResultJson: string
): string;
var
  LResult: TJSONObject;
begin
  Result := '';
  LResult := TJSONObject.ParseJSONValue(AResultJson) as TJSONObject;
  try
    if Assigned(LResult) then
      Result := LResult.GetValue<string>('previewId', '');
  finally
    LResult.Free;
  end;
end;

function TRadIAAgentRuntime.IsProjectCreationObjective: Boolean;
begin
  Result := FObjective.Contains(
    'Create a Delphi project from the user requirements.'
  );
end;

function TRadIAAgentRuntime.ProjectCreationHasRequestedTestsOrCoverage: Boolean;
begin
  Result := FExecutionContract.RequireTests or
    ContainsText(FObjective, 'DUnitX') or
    ContainsText(FObjective, 'test') or
    ContainsText(FObjective, 'coverage') or
    ContainsText(FObjective, 'cobertura');
end;

function TRadIAAgentRuntime.ProjectCreationRequiresExecution: Boolean;
begin
  Result := IsProjectCreationObjective and ContainsText(
    FObjective,
    'runtimeValidation="required"'
  );
end;

function TRadIAAgentRuntime.ResolveRiskName(
  const AToolName: string
): string;
var
  LDescriptor: TRadIAToolDescriptor;
begin
  if Assigned(FDescriptorProvider) and
    FDescriptorProvider.TryGetToolDescriptor(AToolName, LDescriptor) then
    Exit(RadIAToolRiskName(LDescriptor.Risk));
  if IsMutationTool(AToolName) then
    Result := RadIAToolRiskName(trReversibleWrite)
  else
    Result := RadIAToolRiskName(trReadOnly);
end;

procedure TRadIAAgentRuntime.LoadSnapshot(
  const ASnapshotJson: string
);
var
  LContract: TJSONObject;
  LRoot: TJSONObject;
  LPlan: TJSONValue;
  LStepArray: TJSONArray;
  LStepJson: TJSONObject;
  LIndex: Integer;
begin
  LRoot := TJSONObject.ParseJSONValue(ASnapshotJson) as TJSONObject;
  if not Assigned(LRoot) then
    raise EArgumentException.Create('Agent checkpoint is not valid JSON.');
  try
    if LRoot.GetValue<Integer>('schemaVersion', 0) <> 1 then
      raise EArgumentException.Create(
        'Agent checkpoint schema is not supported.'
      );
    FSessionId := LRoot.GetValue<string>('sessionId', '');
    FProjectId := LRoot.GetValue<string>('projectId', '');
    FObjective := LRoot.GetValue<string>('objective', '');
    FMessage := LRoot.GetValue<string>('message', '');
    FStopReason := '';
    FPlanApproved := LRoot.GetValue<Boolean>('planApproved', False);
    LPlan := LRoot.GetValue('plan');
    if Assigned(LPlan) and
      ((LPlan is TJSONObject) or (LPlan is TJSONArray)) then
      FPlanJson := LPlan.ToJSON
    else
      FPlanJson := '';
    FLimits := TRadIAAgentLimits.Create(
      LRoot.GetValue<Integer>('maxSteps', 20),
      LRoot.GetValue<Integer>('maxRepeatedCalls', 3),
      LRoot.GetValue<Integer>(
        'maxDurationMilliseconds',
        15 * 60 * 1000
      ),
      LRoot.GetValue<Integer>('maxTotalTokens', 100000),
      LRoot.GetValue<Int64>('maxEstimatedCostMicros', 0),
      LRoot.GetValue<Integer>('maxDecisionContextCharacters', 120000)
    );
    LContract := nil;
    LPlan := LRoot.GetValue('executionContract');
    if LPlan is TJSONObject then
      LContract := TJSONObject(LPlan);
    if Assigned(LContract) then
      FExecutionContract := TRadIAAgentExecutionContract.Create(
        LContract.GetValue<Integer>('maxFiles', 32),
        LContract.GetValue<Integer>('maxOperations', 20),
        LContract.GetValue<Integer>('summaryEverySteps', 5),
        LContract.GetValue<Boolean>('requireBuild', True),
        LContract.GetValue<Boolean>('requireTests', False),
        LContract.GetValue<string>(
          'completionCriteria',
          'Complete the approved plan and validation gates.'
        )
      )
    else
      FExecutionContract := TRadIAAgentExecutionContract.Default;
    FPeriodicSummary := LRoot.GetValue<string>('periodicSummary', '');
    FElapsedBeforeRunMilliseconds := LRoot.GetValue<Int64>(
      'elapsedMilliseconds',
      0
    );
    FPromptTokensBeforeRun := LRoot.GetValue<Integer>(
      'promptTokens',
      0
    );
    FCompletionTokensBeforeRun := LRoot.GetValue<Integer>(
      'completionTokens',
      0
    );
    FEstimatedCostMicrosBeforeRun := LRoot.GetValue<Int64>(
      'estimatedCostMicros',
      0
    );
    FSteps.Clear;
    LStepArray := LRoot.GetValue<TJSONArray>('steps');
    if Assigned(LStepArray) then
    begin
      for LIndex := 0 to LStepArray.Count - 1 do
      begin
        if not (LStepArray[LIndex] is TJSONObject) then
          Continue;
        LStepJson := TJSONObject(LStepArray[LIndex]);
        FSteps.Add(LoadStep(LStepJson, LIndex + 1));
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

function TRadIAAgentRuntime.LoadAffectedFiles(
  const AStepJson: TJSONObject
): TArray<string>;
var
  LFileArray: TJSONArray;
  LFileIndex: Integer;
  LValue: TJSONValue;
begin
  Result := nil;
  LValue := AStepJson.GetValue('affectedFiles');
  if not (LValue is TJSONArray) then
    Exit;
  LFileArray := TJSONArray(LValue);
  SetLength(Result, LFileArray.Count);
  for LFileIndex := 0 to LFileArray.Count - 1 do
    Result[LFileIndex] := LFileArray[LFileIndex].Value;
end;

function TRadIAAgentRuntime.LoadStep(
  const AStepJson: TJSONObject;
  const ADefaultIndex: Integer
): TRadIAAgentStep;
begin
  Result := Default(TRadIAAgentStep);
  Result.Index := AStepJson.GetValue<Integer>('index', ADefaultIndex);
  Result.ToolName := AStepJson.GetValue<string>('toolName', '');
  Result.ArgumentsJson := AStepJson.GetValue<string>('arguments', '{}');
  Result.RequestedArgumentsJson := AStepJson.GetValue<string>('requestedArguments', '');
  Result.CorrelationId := AStepJson.GetValue<string>('correlationId', '');
  Result.Success := AStepJson.GetValue<Boolean>('success', False);
  Result.ResultJson := AStepJson.GetValue<string>('result', '');
  Result.ResultArtifactId := AStepJson.GetValue<string>(
    'resultArtifactId',
    ''
  );
  Result.ResultArtifactHash := AStepJson.GetValue<string>(
    'resultArtifactHash',
    ''
  );
  Result.ResultArtifactCharacters := AStepJson.GetValue<Integer>(
    'resultArtifactCharacters',
    0
  );
  Result.ErrorCode := AStepJson.GetValue<string>('errorCode', '');
  Result.ErrorMessage := AStepJson.GetValue<string>('errorMessage', '');
  Result.StartedElapsedMilliseconds := AStepJson.GetValue<Int64>(
    'startedElapsedMilliseconds',
    0
  );
  Result.DurationMilliseconds := AStepJson.GetValue<Int64>(
    'durationMilliseconds',
    0
  );
  Result.Mutation := AStepJson.GetValue<Boolean>(
    'mutation',
    IsMutationTool(Result.ToolName)
  );
  Result.ReplayOfStepIndex := AStepJson.GetValue<Integer>(
    'replayOfStepIndex',
    0
  );
  Result.Risk := AStepJson.GetValue<string>(
    'risk',
    ResolveRiskName(Result.ToolName)
  );
  Result.AffectedFiles := LoadAffectedFiles(AStepJson);
end;

procedure TRadIAAgentRuntime.NotifyAndCheckpoint;
var
  LSnapshot: string;
begin
  LSnapshot := BuildSnapshotJson(False);
  FCheckpointStore.Save(FSessionId, LSnapshot);
  if Assigned(FObserver) then
    FObserver.AgentStateChanged(LSnapshot);
end;

procedure TRadIAAgentRuntime.RequestCancel;
begin
  TInterlocked.Exchange(FCancelRequested, 1);
  if Assigned(FCancellationToken) then
    FCancellationToken.Request;
end;

procedure TRadIAAgentRuntime.RequestPause;
begin
  TInterlocked.Exchange(FPauseRequested, 1);
end;

procedure TRadIAAgentRuntime.ResetRun;
begin
  FSteps.Clear;
  FStatus := asIdle;
  FObjective := '';
  FSessionId := '';
  FProjectId := '';
  FMessage := '';
  FStopReason := '';
  FPlanJson := '';
  FPlanApproved := False;
  TInterlocked.Exchange(FPauseRequested, 0);
  TInterlocked.Exchange(FCancelRequested, 0);
  FLastCallSignature := '';
  FRepeatedCallCount := 0;
  FElapsedBeforeRunMilliseconds := 0;
  FRunStartedTimestamp := 0;
  FPromptTokensBeforeRun := 0;
  FCompletionTokensBeforeRun := 0;
  FEstimatedCostMicrosBeforeRun := 0;
  FDecisionCount := 0;
  FFirstDecisionDurationMilliseconds := -1;
  FToolCallCount := 0;
  FToolFailureCount := 0;
  FSuppressedToolCallCount := 0;
  FRepeatedDecisionCount := 0;
  FRecoveredRepeatCount := 0;
  FValidationRejectionCount := 0;
  FReplayOfStepIndex := 0;
  FExecutionContract := TRadIAAgentExecutionContract.Default;
  FPeriodicSummary := '';
  FCancellationToken := TRadIAAgentCancellationToken.Create;
end;

function TRadIAAgentRuntime.ValidationAllowsCompletion(
  out AMessage: string
): Boolean;
var
  LValidation: TRadIAAgentValidationState;
begin
  LValidation := AnalyzeValidationState;
  if HasUnappliedPreparedPatch then
  begin
    AMessage :=
      'Validation gate rejected completion: apply the prepared patch or wait ' +
      'for the configured write-consent policy before claiming completion.';
    Exit(False);
  end;
  if not ProjectCreationAllowsCompletion(AMessage) then
    Exit(False);
  if LValidation.MutationPending and FExecutionContract.RequireBuild and
    not LValidation.BuildPassed then
  begin
    AMessage :=
      'Validation gate rejected completion: save changed task buffers, then run BuildProject successfully ' +
      'after the latest source or Designer mutation.';
    Exit(False);
  end;
  if LValidation.MutationPending and FExecutionContract.RequireTests and
    not LValidation.TestsRun then
  begin
    AMessage :=
      'Validation gate rejected completion: run the required tests after ' +
      'the latest mutation.';
    Exit(False);
  end;
  if ProjectCreationRequiresExecution and not LValidation.ExecutionRun then
  begin
    AMessage :=
      'Validation gate rejected completion: start the created application ' +
      'and record successful execution evidence.';
    Exit(False);
  end;
  if ProjectCreationRequiresExecution and not LValidation.ExecutionPassed then
  begin
    AMessage :=
      'Validation gate rejected completion: the created application did not ' +
      'start successfully.';
    Exit(False);
  end;
  if LValidation.TestsRun and not LValidation.TestsPassed then
  begin
    AMessage :=
      'Validation gate rejected completion: the latest DUnitX run failed. ' +
      'Inspect the report, correct the cause, rebuild, and rerun tests.';
    Exit(False);
  end;
  AMessage := '';
  Result := True;
end;

function TRadIAAgentRuntime.ProjectCreationAllowsCompletion(
  out AMessage: string
): Boolean;
begin
  Result := not IsProjectCreationObjective;
  if Result then
    Exit;
  if not HasSuccessfulToolStep('PreviewProjectTemplate') then
  begin
    AMessage :=
      'Validation gate rejected completion: call PreviewProjectTemplate ' +
      'and use its successful result before creating the project.';
    Exit(False);
  end;
  if not HasSuccessfulToolStep('CreateProjectFromTemplate') then
  begin
    AMessage :=
      'Validation gate rejected completion: call CreateProjectFromTemplate ' +
      'with the reviewed preview before claiming completion.';
    Exit(False);
  end;
  if not HasSuccessfulToolStep('OpenCreatedProject') then
  begin
    AMessage :=
      'Validation gate rejected completion: open the created project in the IDE.';
    Exit(False);
  end;
  AMessage := '';
  Result := True;
end;

function TRadIAAgentRuntime.Resume(
  const ASessionId: string
): TRadIAAgentRunResult;
var
  LSnapshot: string;
begin
  ResetRun;
  if not FCheckpointStore.TryLoad(ASessionId, LSnapshot) then
    raise EArgumentException.Create(
      'Agent checkpoint was not found for the requested session.'
    );
  LoadSnapshot(LSnapshot);
  if FSessionId <> ASessionId then
    raise EArgumentException.Create(
      'Agent checkpoint session does not match the requested session.'
    );
  if HasValidPlan and not FPlanApproved then
    FPlanApproved := True;
  TInterlocked.Exchange(FPauseRequested, 0);
  TInterlocked.Exchange(FCancelRequested, 0);
  if FSteps.Count > 0 then
  begin
    FLastCallSignature := BuildCallSignature(TRadIAAgentDecision.CallTool(
      FSteps.Last.ToolName, FSteps.Last.ArgumentsJson));
    FRepeatedCallCount := 1;
  end;
  FStatus := asRunning;
  FStopReason := '';
  FRunStartedTimestamp := TStopwatch.GetTimeStamp;
  Result := ExecuteLoop;
end;

function TRadIAAgentRuntime.ReplayStep(
  const ASessionId: string;
  const AStepIndex: Integer
): TRadIAAgentRunResult;
var
  LDecision: TRadIAAgentDecision;
  LFound: Boolean;
  LOriginalStep: TRadIAAgentStep;
  LRoot: TJSONObject;
  LSnapshot: string;
  LStep: TRadIAAgentStep;
  LValue: TJSONValue;
begin
  ResetRun;
  if not FCheckpointStore.TryLoad(ASessionId, LSnapshot) then
    raise EArgumentException.Create(
      'Agent checkpoint was not found for the requested session.'
    );
  LValue := TJSONObject.ParseJSONValue(LSnapshot);
  if not (LValue is TJSONObject) then
  begin
    LValue.Free;
    raise EArgumentException.Create('Agent checkpoint is not valid JSON.');
  end;
  LRoot := TJSONObject(LValue);
  try
    if not SameText(LRoot.GetValue<string>('status', ''), 'paused') then
      raise EInvalidOp.Create(
        'Agent steps can only be replayed while the run is paused.'
      );
  finally
    LRoot.Free;
  end;
  LoadSnapshot(LSnapshot);
  if FSessionId <> ASessionId then
    raise EArgumentException.Create(
      'Agent checkpoint session does not match the requested session.'
    );
  if (FSteps.Count > 0) and
    ((FSteps.Count mod FLimits.MaxSteps) = 0) and
    not HasRecentStepProgress then
    raise EInvalidOp.Create(
      'Agent step replay cannot extend a window without successful tool results.'
    );
  LFound := False;
  for LStep in FSteps do
  begin
    if LStep.Index = AStepIndex then
    begin
      LOriginalStep := LStep;
      LFound := True;
      Break;
    end;
  end;
  if not LFound then
    raise EArgumentException.Create(
      'The requested agent step was not found.'
    );
  FStatus := asPaused;
  FRunStartedTimestamp := TStopwatch.GetTimeStamp;
  FReplayOfStepIndex := AStepIndex;
  try
    LDecision := TRadIAAgentDecision.CallTool(
      LOriginalStep.ToolName,
      LOriginalStep.ArgumentsJson
    );
    ExecuteToolDecision(LDecision);
  finally
    FReplayOfStepIndex := 0;
  end;
  if FSteps.Last.Success then
    ChangeStatus(
      asPaused,
      Format('Step %d replayed successfully; review before resuming.', [
        AStepIndex
      ])
    )
  else
    ChangeStatus(
      asPaused,
      Format('Step %d replay failed; review the result before resuming.', [
        AStepIndex
      ])
    );
  Result := TRadIAAgentRunResult.Create(
    FStatus,
    FMessage,
    FSteps.Count
  );
end;

function TRadIAAgentRuntime.HasValidPlan: Boolean;
var
  LPlan: TJSONValue;
begin
  LPlan := TJSONObject.ParseJSONValue(FPlanJson);
  try
    Result := Assigned(LPlan) and
      ((LPlan is TJSONArray) or (LPlan is TJSONObject));
  finally
    LPlan.Free;
  end;
end;

function TRadIAAgentRuntime.SnapshotJson: string;
begin
  Result := BuildSnapshotJson(False);
end;

function TRadIAAgentRuntime.Start(
  const AObjective: string;
  const ASessionId: string;
  const AProjectId: string;
  const ALimits: TRadIAAgentLimits
): TRadIAAgentRunResult;
begin
  Result := Start(
    AObjective,
    ASessionId,
    AProjectId,
    ALimits,
    TRadIAAgentExecutionContract.ForObjective(AObjective)
  );
end;

function TRadIAAgentRuntime.Start(
  const AObjective: string;
  const ASessionId: string;
  const AProjectId: string;
  const ALimits: TRadIAAgentLimits;
  const AExecutionContract: TRadIAAgentExecutionContract
): TRadIAAgentRunResult;
begin
  ValidateStart(AObjective, ASessionId);
  ResetRun;
  FObjective := Trim(AObjective);
  FSessionId := ASessionId;
  FProjectId := AProjectId;
  FLimits := ALimits;
  FExecutionContract := AExecutionContract;
  FRunStartedTimestamp := TStopwatch.GetTimeStamp;
  Result := ExecuteLoop;
end;

procedure TRadIAAgentRuntime.ValidateStart(
  const AObjective: string;
  const ASessionId: string
);
begin
  if Trim(AObjective) = '' then
    raise EArgumentException.Create(
      'Agent objective must not be empty.'
    );
  if Trim(ASessionId) = '' then
    raise EArgumentException.Create(
      'Agent session id must not be empty.'
    );
end;

end.
