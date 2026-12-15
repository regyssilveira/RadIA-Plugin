program RadIARealModelBenchmark;

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  RadIA.Core.AgentRuntime,
  RadIA.Core.AgentProvider,
  RadIA.Core.AgentResultStore,
  RadIA.Core.AgentResultTools,
  RadIA.Core.ToolRegistry,
  RadIA.Core.Tools,
  RadIA.Core.Interfaces,
  RadIA.Core.Types,
  RadIA.Core.Cache,
  RadIA.Core.TokenUsage,
  RadIA.Core.HierarchicalSettings,
  RadIA.Core.Logger;

type
  TRadIABenchmarkLogger = class(TInterfacedObject, IRadIALogger)
  public
    procedure Log(const AMsg, ATag: string);
    procedure Configure(const AEnabled: Boolean; const APath: string; const AMaxSizeKB: Integer);
  end;

  TRadIABenchmarkService = class(TInterfacedObject, IRadIAService)
  public
    function GetEffectiveSystemPrompt: string;
    procedure ResolveParameters(const AProviderName: string; const AProfile: TAIRequestProfile;
      out ATemperature: Double; out AMaxTokens: Integer);
    function CreateActiveProvider: IRadIAProvider;
    function TrimHistory(const AHistory: TArray<IRadIAChatMessage>): TArray<IRadIAChatMessage>;
    procedure SendPrompt(const APrompt: string; const AHistory: TArray<IRadIAChatMessage>;
      const ACallback: TCompletionCallback; const AProfile: TAIRequestProfile = rpGeneralChat);
    procedure SendPromptStream(const APrompt: string; const AHistory: TArray<IRadIAChatMessage>;
      const ACallback: TStreamChunkCallback; const AProfile: TAIRequestProfile = rpGeneralChat);
    procedure SendPromptStreamWithSettings(const APrompt: string;
      const AHistory: TArray<IRadIAChatMessage>; const ACallback: TStreamChunkCallback;
      const AProfile: TAIRequestProfile; const ASettings: TRadIAExecutionSettings);
    procedure CancelCurrentRequest;
    procedure ClearCache;
    function ListCacheEntries: TArray<TRadIACacheEntrySnapshot>;
    function RemoveCacheEntry(const AHash: string): Boolean;
  end;

  TRadIABenchmarkExecutor = class(TInterfacedObject, IRadIAToolExecutor, IRadIAToolDescriptorProvider)
  private
    FRecovery: IRadIAToolRegistry;
    FCatalog: string;
  public
    constructor Create(const AStore: IRadIAAgentResultStore; const ACatalog: string);
    function Execute(const ARequest: TRadIAToolRequest): TRadIAToolResult;
    function TryGetToolDescriptor(const AName: string; out ADescriptor: TRadIAToolDescriptor): Boolean;
  end;

procedure Emit(const AKind, AField, AValue: string);
var
  LJson: TJSONObject;
begin
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('kind', AKind);
    LJson.AddPair(AField, AValue);
    Writeln(LJson.ToJSON);
    Flush(Output);
  finally
    LJson.Free;
  end;
end;

function Receive: TJSONObject;
var
  LLine: string;
begin
  if Eof(Input) then
    raise EReadError.Create('Benchmark host closed the input stream.');
  Readln(LLine);
  Result := TJSONObject.ParseJSONValue(LLine) as TJSONObject;
  if not Assigned(Result) then
    raise EReadError.Create('Benchmark host returned invalid JSON.');
end;

procedure TRadIABenchmarkLogger.Log(const AMsg, ATag: string);
begin
  if ATag = 'AgentMetrics' then
    Emit('metric', 'payload', AMsg);
end;

procedure TRadIABenchmarkLogger.Configure(
  const AEnabled: Boolean; const APath: string; const AMaxSizeKB: Integer);
begin
  // The host collects sanitized metrics directly from stdout.
end;

function TRadIABenchmarkService.GetEffectiveSystemPrompt: string;
begin
  Result := '';
end;

procedure TRadIABenchmarkService.ResolveParameters(const AProviderName: string;
  const AProfile: TAIRequestProfile; out ATemperature: Double; out AMaxTokens: Integer);
begin
  ATemperature := 0;
  AMaxTokens := 0;
end;

function TRadIABenchmarkService.CreateActiveProvider: IRadIAProvider;
begin
  Result := nil;
end;

function TRadIABenchmarkService.TrimHistory(
  const AHistory: TArray<IRadIAChatMessage>): TArray<IRadIAChatMessage>;
begin
  Result := AHistory;
end;

procedure TRadIABenchmarkService.SendPrompt(const APrompt: string;
  const AHistory: TArray<IRadIAChatMessage>; const ACallback: TCompletionCallback;
  const AProfile: TAIRequestProfile);
var
  LReply: TJSONObject;
  LUsage: TTokenUsage;
begin
  Emit('decision', 'prompt', APrompt);
  LReply := Receive;
  try
    LUsage := TTokenUsage.Empty;
    LUsage.PromptTokens := LReply.GetValue<Integer>('inputTokens', 0);
    LUsage.CompletionTokens := LReply.GetValue<Integer>('outputTokens', 0);
    LUsage.TotalTokens := LUsage.PromptTokens + LUsage.CompletionTokens;
    ACallback(LReply.GetValue<string>('text', ''), LReply.GetValue<string>('error', ''), False, LUsage);
  finally
    LReply.Free;
  end;
end;

procedure TRadIABenchmarkService.SendPromptStream(const APrompt: string;
  const AHistory: TArray<IRadIAChatMessage>; const ACallback: TStreamChunkCallback;
  const AProfile: TAIRequestProfile);
begin
  raise ENotSupportedException.Create('The benchmark uses non-streaming decisions.');
end;

procedure TRadIABenchmarkService.SendPromptStreamWithSettings(const APrompt: string;
  const AHistory: TArray<IRadIAChatMessage>; const ACallback: TStreamChunkCallback;
  const AProfile: TAIRequestProfile; const ASettings: TRadIAExecutionSettings);
begin
  raise ENotSupportedException.Create('The benchmark uses non-streaming decisions.');
end;

procedure TRadIABenchmarkService.CancelCurrentRequest;
begin
  // Each model invocation is bounded and cancelled by the supervising host.
end;

procedure TRadIABenchmarkService.ClearCache;
begin
  // The benchmark has no response cache.
end;

function TRadIABenchmarkService.ListCacheEntries: TArray<TRadIACacheEntrySnapshot>;
begin
  Result := [];
end;

function TRadIABenchmarkService.RemoveCacheEntry(const AHash: string): Boolean;
begin
  Result := False;
end;

constructor TRadIABenchmarkExecutor.Create(const AStore: IRadIAAgentResultStore; const ACatalog: string);
begin
  inherited Create;
  FCatalog := ACatalog;
  FRecovery := TRadIAToolRegistry.Create;
  RegisterRadIAAgentResultTools(FRecovery, AStore);
end;

function TRadIABenchmarkExecutor.TryGetToolDescriptor(const AName: string;
  out ADescriptor: TRadIAToolDescriptor): Boolean;
var
  LTool: IRadIATool;
  LCatalog: TJSONArray;
  LValue: TJSONValue;
  LEntry: TJSONObject;
  LRisk: TRadIAToolRisk;
begin
  if FRecovery.TryResolve(AName, LTool) then
  begin
    ADescriptor := LTool.Descriptor;
    Exit(True);
  end;
  Result := False;
  LCatalog := TJSONObject.ParseJSONValue(FCatalog) as TJSONArray;
  try
    for LValue in LCatalog do
    begin
      LEntry := LValue as TJSONObject;
      if not SameText(LEntry.GetValue<string>('name'), AName) then
        Continue;
      for LRisk := Low(TRadIAToolRisk) to High(TRadIAToolRisk) do
        if SameText(RadIAToolRiskName(LRisk), LEntry.GetValue<string>('risk')) then
        begin
          ADescriptor := TRadIAToolDescriptor.Create(AName, '1', 'Native IDE benchmark tool',
            LEntry.GetValue<string>('inputSchema'), '{"type":"object"}', LRisk);
          Exit(True);
        end;
    end;
  finally
    LCatalog.Free;
  end;
end;

function TRadIABenchmarkExecutor.Execute(const ARequest: TRadIAToolRequest): TRadIAToolResult;
var
  LTool: IRadIATool;
  LJson: TJSONObject;
  LReply: TJSONObject;
begin
  if FRecovery.TryResolve(ARequest.ToolName, LTool) then
    Exit(LTool.Execute(ARequest));
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('name', ARequest.ToolName);
    LJson.AddPair('arguments', ARequest.ArgumentsJson);
    Emit('tool', 'request', LJson.ToJSON);
  finally
    LJson.Free;
  end;
  LReply := Receive;
  try
    if LReply.GetValue<Boolean>('success', False) then
      Result := TRadIAToolResult.Succeeded(LReply.GetValue<string>('content', '{}'))
    else
      Result := TRadIAToolResult.Failed(LReply.GetValue<string>('errorCode', 'tool_failed'),
        LReply.GetValue<string>('error', 'Native tool failed.'));
  finally
    LReply.Free;
  end;
end;

procedure Run;
var
  LInput: TJSONObject;
  LService: IRadIAService;
  LProvider: IRadIAAgentDecisionProvider;
  LStore: IRadIAAgentResultStore;
  LCheckpoints: IRadIAAgentCheckpointStore;
  LExecutor: IRadIAToolExecutor;
  LRuntime: TRadIAAgentRuntime;
  LResult: TRadIAAgentRunResult;
  LRoot: string;
  LSession: string;
begin
  TLogger.SetActiveLogger(TRadIABenchmarkLogger.Create);
  LInput := Receive;
  try
    LRoot := LInput.GetValue<string>('outputRoot');
    LSession := LInput.GetValue<string>('sessionId');
    LService := TRadIABenchmarkService.Create;
    LProvider := TRadIAAgentServiceDecisionProvider.Create(LService, [],
      TRadIAAgentProviderSettings.Default(LInput.GetValue<string>('catalog')));
    LStore := TRadIAAgentFileResultStore.Create(TPath.Combine(LRoot, 'artifacts'));
    LCheckpoints := TRadIAAgentFileCheckpointStore.Create(TPath.Combine(LRoot, 'checkpoints'));
    LExecutor := TRadIABenchmarkExecutor.Create(LStore, LInput.GetValue<string>('catalog'));
    LRuntime := TRadIAAgentRuntime.Create(LExecutor, LProvider, LCheckpoints, nil, nil, LStore);
    try
      LResult := LRuntime.Start(LInput.GetValue<string>('objective'), LSession, 'benchmark',
        TRadIAAgentLimits.Create(20, 3, 600000, 0));
      if LResult.Status = asAwaitingApproval then
        LResult := LRuntime.Resume(LSession);
      Emit('result', 'snapshot', LRuntime.SnapshotJson);
    finally
      LRuntime.Free;
    end;
  finally
    LInput.Free;
  end;
end;

begin
  try
    SetTextCodePage(Input, CP_UTF8);
    SetTextCodePage(Output, CP_UTF8);
    Run;
  except
    on E: Exception do
    begin
      Emit('fatal', 'message', E.Message);
      ExitCode := 1;
    end;
  end;
end.
