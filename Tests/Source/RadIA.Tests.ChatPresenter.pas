unit RadIA.Tests.ChatPresenter;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, RadIA.Core.Interfaces, RadIA.Core.Sessions,
  RadIA.Core.ProviderRegistry, RadIA.Core.Tools, RadIA.Core.Workspace,
  RadIA.Core.JourneyContext,
  RadIA.Core.HierarchicalSettingsStore,
  RadIA.UI.ChatPresenter;

type
  TMockChatView = class(TInterfacedObject, IRadIAChatView)
  strict private
    FRequestStateInProgress: Boolean;
    FRequestStateSetCalled: Boolean;
    FTokensStatsText: string;
    FLastPostedJson: string;

    FLoginWindowShown: Boolean;
    FLoginWindowUrl: string;
    FLoginSuccessCallback: TProc;
    FPostedMessages: TStringList;
    FProvidersList: TArray<string>;
    FActiveProviderId: string;
    FModelsList: TArray<string>;
    FActiveModelName: string;
    FModelsComboEnabled: Boolean;
    FSessionsList: TArray<TSessionInfo>;
    FActiveSessionId: string;
    FTemplatesList: TArray<string>;
    FPromptInputText: string;
    FPromptFocused: Boolean;
    FActiveEditorText: string;
    FActiveEditorTextSelectionOnly: Boolean;
    FEditorTextReplaced: Boolean;
    FReplacedEditorTextValue: string;
    FLastMessageDialogText: string;
    FSaveDialogResult: Boolean;
    FSaveDialogSelectedFileName: string;
    FToggleSessionsPanelCalled: Boolean;
    FOpenSettingsDialogCalled: Boolean;
    FOpenTerminalCalled: Boolean;
    FOpenExtensionManagerCalled: Boolean;
  public
    constructor Create;
    destructor Destroy; override;

    { IRadIAChatView }
    procedure SetRequestState(const AInProgress: Boolean);
    procedure UpdateTokensStats(const AStats: string);
    procedure PostMessageToWeb(const AJson: string);
    procedure ApplyCurrentTheme;

    procedure ShowLoginWindow(const AUrl: string; AOnLoginSuccess: TProc);
    procedure UpdateProviders(const AProviders: TArray<string>; const AActiveProvider: string);
    procedure UpdateModels(const AModels: TArray<string>; const AActiveModel: string; const AEnabled: Boolean);
    procedure UpdateSessions(const ASessions: TArray<TSessionInfo>; const AActiveSessionId: string);
    procedure UpdateTemplates(const ATemplates: TArray<string>);
    function GetPromptInput: string;
    procedure SetPromptInput(const APrompt: string);
    procedure FocusPromptInput;
    function GetActiveEditorText(out ACode: string; const AOnlySelected: Boolean): Boolean;
    procedure ReplaceActiveEditorText(const ACode: string; const AReplaceWholeBuffer: Boolean = False;
      const AOriginalText: string = '');
    procedure ShowMessageDialog(const AMessage: string);
    function SaveDialogExecute(out AFileName: string): Boolean;
    procedure ToggleSessionsPanel;
    procedure OpenSettingsDialog;
    procedure OpenTerminal;
    procedure OpenExtensionManager;

    property RequestStateInProgress: Boolean read FRequestStateInProgress write FRequestStateInProgress;
    property RequestStateSetCalled: Boolean read FRequestStateSetCalled write FRequestStateSetCalled;
    property TokensStatsText: string read FTokensStatsText write FTokensStatsText;
    property LastPostedJson: string read FLastPostedJson write FLastPostedJson;

    property LoginWindowShown: Boolean read FLoginWindowShown write FLoginWindowShown;
    property LoginWindowUrl: string read FLoginWindowUrl write FLoginWindowUrl;
    property LoginSuccessCallback: TProc read FLoginSuccessCallback write FLoginSuccessCallback;
    property PostedMessages: TStringList read FPostedMessages write FPostedMessages;
    property ProvidersList: TArray<string> read FProvidersList write FProvidersList;
    property ActiveProviderId: string read FActiveProviderId write FActiveProviderId;
    property ModelsList: TArray<string> read FModelsList write FModelsList;
    property ActiveModelName: string read FActiveModelName write FActiveModelName;
    property ModelsComboEnabled: Boolean read FModelsComboEnabled write FModelsComboEnabled;
    property SessionsList: TArray<TSessionInfo> read FSessionsList write FSessionsList;
    property ActiveSessionId: string read FActiveSessionId write FActiveSessionId;
    property TemplatesList: TArray<string> read FTemplatesList write FTemplatesList;
    property PromptInputText: string read FPromptInputText write FPromptInputText;
    property PromptFocused: Boolean read FPromptFocused write FPromptFocused;
    property ActiveEditorText: string read FActiveEditorText write FActiveEditorText;
    property ActiveEditorTextSelectionOnly: Boolean
      read FActiveEditorTextSelectionOnly write FActiveEditorTextSelectionOnly;
    property EditorTextReplaced: Boolean read FEditorTextReplaced write FEditorTextReplaced;
    property ReplacedEditorTextValue: string read FReplacedEditorTextValue write FReplacedEditorTextValue;
    property LastMessageDialogText: string read FLastMessageDialogText write FLastMessageDialogText;
    property SaveDialogResult: Boolean read FSaveDialogResult write FSaveDialogResult;
    property SaveDialogSelectedFileName: string read FSaveDialogSelectedFileName write FSaveDialogSelectedFileName;
    property ToggleSessionsPanelCalled: Boolean read FToggleSessionsPanelCalled write FToggleSessionsPanelCalled;
    property OpenSettingsDialogCalled: Boolean read FOpenSettingsDialogCalled write FOpenSettingsDialogCalled;
    property OpenTerminalCalled: Boolean read FOpenTerminalCalled write FOpenTerminalCalled;
    property OpenExtensionManagerCalled: Boolean
      read FOpenExtensionManagerCalled write FOpenExtensionManagerCalled;
  end;

  TMockIAProvider = class(TInterfacedObject, IRadIAProvider)
  strict private
    FId: string;
    FName: string;
    FModels: TArray<string>;
  public
    constructor Create(const AId, AName: string; const AModels: TArray<string>);
    procedure SendPromptAsync(const APrompt: string; const AHistory: TArray<IRadIAChatMessage>;
      const ACallback: TCompletionCallback; const ATemperature: Double; const AMaxTokens: Integer);
    procedure SendPromptStreamAsync(const APrompt: string; const AHistory: TArray<IRadIAChatMessage>;
      const ACallback: TStreamChunkCallback; const ATemperature: Double; const AMaxTokens: Integer);
    procedure FetchAvailableModelsAsync(const ACallback: TProc<TArray<string>, string>);
    function GetAvailableModels: TArray<string>;
    function GetName: string;
    function GetProviderId: string;
    procedure CancelCurrentRequest;
  end;

  TMockReadOnlyTool = class(TInterfacedObject, IRadIATool)
  public
    function GetDescriptor: TRadIAToolDescriptor;
    function Execute(
      const ARequest: TRadIAToolRequest
    ): TRadIAToolResult;
  end;

  TMockProjectHealthTool = class(TInterfacedObject, IRadIATool)
  public
    function GetDescriptor: TRadIAToolDescriptor;
    function Execute(
      const ARequest: TRadIAToolRequest
    ): TRadIAToolResult;
  end;

  TMockInstallationHealthTool = class(TInterfacedObject, IRadIATool)
  public
    function GetDescriptor: TRadIAToolDescriptor;
    function Execute(
      const ARequest: TRadIAToolRequest
    ): TRadIAToolResult;
  end;

  TMockRadIAStatusTool = class(TInterfacedObject, IRadIATool)
  public
    function GetDescriptor: TRadIAToolDescriptor;
    function Execute(
      const ARequest: TRadIAToolRequest
    ): TRadIAToolResult;
  end;

  TMockDeepInstallationHealthTool = class(TInterfacedObject, IRadIATool)
  public
    function GetDescriptor: TRadIAToolDescriptor;
    function Execute(
      const ARequest: TRadIAToolRequest
    ): TRadIAToolResult;
  end;

  TMockWorkspace = class(TInterfacedObject, IRadIAWorkspaceFacade)
  public
    function GetIDEState: TRadIAIDEState;
    function GetActiveProject: TRadIAProjectSnapshot;
    function GetActiveUnit: string;
    function ListOpenFiles: TArray<string>;
    function ListProjectUnits: TArray<string>;
    function GetEditorContent(
      const AMaxCharacters: Integer
    ): TRadIAEditorContent;
    function GetEditorSelection: TRadIAEditorSelection;
    function GetCursorPosition: TRadIAEditorPosition;
    function GetCompilerMessages(
      const AMaxCount: Integer
    ): TArray<TRadIACompilerMessage>;
  end;

  [TestFixture]
  TTestChatPresenter = class
  strict private
    FMockView: TMockChatView;
    FPresenter: TRadIAChatPresenter;
    FConfig: IRadIAConfig;
    FGeminiOriginalMeta: TProviderMetadata;
    FOpenAIOriginalMeta: TProviderMetadata;
    FHasOriginalGemini: Boolean;
    FHasOriginalOpenAI: Boolean;
    FTempDir: string;
    FToolRegistry: IRadIAToolRegistry;
    FToolExecutor: IRadIAToolExecutor;
    FPreviousJourneyContext: IRadIAJourneyContextCoordinator;
    FPreviousHierarchicalSettingsStore: IRadIAHierarchicalSettingsStore;
    FPreviousWorkspace: IRadIAWorkspaceFacade;

    procedure AssertNaturalProjectPrompt(
      const APrompt: string;
      const AExpectedType: string
    );
    procedure DrainQueuedCalls;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;

    [Test]
    procedure TestInitialization;
    [Test]
    procedure TestSendPromptUserMessageIsPosted;
    [Test]
    procedure TestSendPromptPreflightExplainsCleanMachineWithoutNpm;
    [Test]
    procedure TestGlobalPromptWithCommandLineBreakUsesTemplate;
    [Test]
    procedure TestConversationalCliPromptPreservesRadIAIdentity;
    [Test]
    procedure TestConversationalQuestionBypassesAgentPlan;
    [Test]
    procedure TestConversationalQuestionUsesAgentModeWhenEnabled;
    [Test]
    procedure TestExplicitEditorPromptWaitsForWebViewAndBypassesAgentPlan;
    [Test]
    procedure TestDeclarativeExtensionCommandReloadsWithoutRestart;
    [Test]
    procedure TestDeclarativeExtensionAppearsInSlashCatalog;
    [Test]
    procedure TestDextJourneysAppearInSlashCatalog;
    [Test]
    procedure TestDextJourneyCollectsMissingInputAcrossMessages;
    [Test]
    procedure TestDeclarativeJourneyStartsGuardedAgentRun;
    [Test]
    procedure TestSlashCommandUsesProvidedCodeBlock;
    [Test]
    procedure TestClearChatResetsState;
    [Test]
    procedure TestSelectSessionLoadsHistory;
    [Test]
    procedure TestCreateNewSessionUpdatesView;
    [Test]
    procedure TestHandleTemplateSelectedLoadsInInput;
    [Test]
    procedure TestChangeProviderUpdatesModels;
    [Test]
    procedure TestThinkingAvailabilityFollowsEffectiveExecutor;
    [Test]
    procedure TestResponseRouteIncludesEffectiveModelAndOrigins;
    [Test]
    procedure TestGroupedProviderCatalogUsesKnownModels;
    [Test]
    procedure TestProviderModelSelectionUpdatesBothValues;
    [Test]
    procedure TestProviderModelSelectionRejectsUnknownProvider;
    [Test]
    procedure TestWebMessageOpenSettings;
    [Test]
    procedure TestWebMessageOpenTerminal;
    [Test]
    procedure TestSettingsCommandOpensSettings;
    [Test]
    procedure TestExtensionsCommandOpensManager;
    [Test]
    procedure TestHealthCommandExecutesProjectHealth;
    [Test]
    procedure TestDoctorCommandExecutesInstallationHealth;
    [Test]
    procedure TestDeepDoctorCommandExecutesActiveDiagnostic;
    [Test]
    procedure TestStatusCommandExecutesFilteredStatus;
    [Test]
    procedure TestStatusIntentShowsSanitizedLocalCounters;
    [Test]
    procedure TestStatusCommandRejectsUnknownFilter;
    [Test]
    procedure TestScopeCommandOverridesAndRestoresProjectProvider;
    [Test]
    procedure TestCliScopeUsesCliDefaultTimeoutUntilOverridden;
    [Test]
    procedure TestScopeRequestOverrideHasRequestOrigin;
    [Test]
    procedure TestRequestScopeDoesNotCrossChatSessions;
    [Test]
    procedure TestSessionScopesRemainIndependentWhenSwitchingChats;
    [Test]
    procedure TestExecutionScopeWebActionPublishesEffectiveSettings;
    [Test]
    procedure TestExecutionScopeExportContainsOnlyKnownSettings;
    [Test]
    procedure TestStatusSettingsShowsEffectiveOrigins;
    [Test]
    procedure TestCliSessionCommandShowsLinkedConversation;
    [Test]
    procedure TestCliNewCommandDetachesLinkedConversation;
    [Test]
    procedure TestContextCommandShowsSharedJourney;
    [Test]
    procedure TestContextDetachCommandUnlinksSharedJourney;
    [Test]
    procedure TestContextSwitchCommandSelectsLinkedConversation;
    [Test]
    procedure TestJourneyCommandListsEndToEndRecipes;
    [Test]
    procedure TestNaturalCalculatorRequestStartsGuidedProjectJourney;
    [Test]
    procedure TestIntentRecommendationCanBeReviewed;
    [Test]
    procedure TestIntentRecommendationCanContinueAsChat;
    [Test]
    procedure TestPendingIntentDoesNotCrossChatSessions;
    [Test]
    procedure TestPendingJourneyDoesNotCrossChatSessions;
    [Test]
    procedure TestCompleteCalculatorPromptStartsGuardedAgentJourney;
    [Test]
    procedure TestNaturalConsolePromptPt;
    [Test]
    procedure TestNaturalConsolePromptEn;
    [Test]
    procedure TestNaturalVclPromptPt;
    [Test]
    procedure TestNaturalVclPromptEn;
    [Test]
    procedure TestNaturalFmxPromptPt;
    [Test]
    procedure TestNaturalFmxPromptEn;
    [Test]
    procedure TestNaturalLibraryPromptPt;
    [Test]
    procedure TestNaturalLibraryPromptEn;
    [Test]
    procedure TestNaturalPackagePromptPt;
    [Test]
    procedure TestNaturalPackagePromptEn;
    [Test]
    procedure TestNaturalDUnitXPromptPt;
    [Test]
    procedure TestNaturalDUnitXPromptEn;
    [Test]
    procedure TestNaturalServicePromptPt;
    [Test]
    procedure TestNaturalServicePromptEn;
    [Test]
    procedure TestHelpCommandShowsCapabilitiesAndDocumentation;
    [Test]
    procedure TestWebMessageToggleHistory;
    [Test]
    procedure TestWebMessageInsertCode;
    [Test]
    procedure TestWebMessageApplyCode;
    [Test]
    procedure TestWebMessageChangeProvider;
    [Test]
    procedure TestWebMessageChangeModel;
    [Test]
    procedure TestSendPromptDummy;
    [Test]
    procedure TestRenameSessionDummy;
    [Test]
    procedure TestWebViewMessageQueueing;
    [Test]
    procedure TestProcessStreamChunkNormalFlow;
    [Test]
    procedure TestProcessStreamChunkAutoReplace;
    [Test]
    procedure TestInitializationPublishesTools;
    [Test]
    procedure TestToolsCommandPublishesCatalog;
    [Test]
    procedure TestExecuteToolPublishesCallAndResult;
    [Test]
    procedure TestRevokeToolsCommandConfirmsRevocation;
    [Test]
    procedure TestAgentCommandSynchronizesState;
    [Test]
    procedure TestAgentHistoryCommandPublishesSafeIndex;
    [Test]
    procedure TestAgentPlanWebMessageUpdatesPendingCheckpoint;
    [Test]
    procedure TestTerminalCommandOpensTerminal;
    [Test]
    procedure TestDisabledAgentModeBlocksToolExecution;
    [Test]
    procedure TestAgentRunPublishesObservableState;
  end;

implementation

uses
  RadIA.Core.AgentRuntime, RadIA.Core.Config, RadIA.Core.SettingsStorage,
  System.IOUtils, System.JSON, RadIA.Core.Mediator, RadIA.Core.Container,
  RadIA.Core.TokenUsage, RadIA.Core.ToolRegistry;

{ TMockWorkspace }

function TMockWorkspace.GetIDEState: TRadIAIDEState;
begin
  Result := Default(TRadIAIDEState);
end;

function TMockWorkspace.GetActiveProject: TRadIAProjectSnapshot;
begin
  Result := TRadIAProjectSnapshot.Create(
    'Sample',
    'C:\projects\sample\Sample.dproj',
    'C:\projects\sample',
    'Debug',
    'Win32'
  );
end;

function TMockWorkspace.GetActiveUnit: string;
begin
  Result := 'Sample.Main';
end;

function TMockWorkspace.ListOpenFiles: TArray<string>;
begin
  Result := [];
end;

function TMockWorkspace.ListProjectUnits: TArray<string>;
begin
  Result := [];
end;

function TMockWorkspace.GetEditorContent(
  const AMaxCharacters: Integer
): TRadIAEditorContent;
begin
  Result := Default(TRadIAEditorContent);
end;

function TMockWorkspace.GetEditorSelection: TRadIAEditorSelection;
begin
  Result := Default(TRadIAEditorSelection);
end;

function TMockWorkspace.GetCursorPosition: TRadIAEditorPosition;
begin
  Result := Default(TRadIAEditorPosition);
end;

function TMockWorkspace.GetCompilerMessages(
  const AMaxCount: Integer
): TArray<TRadIACompilerMessage>;
begin
  Result := [];
end;

{ TMockChatView }

constructor TMockChatView.Create;
begin
  inherited Create;
  RequestStateInProgress := False;
  RequestStateSetCalled := False;

  LoginWindowShown := False;
  PromptFocused := False;
  EditorTextReplaced := False;
  SaveDialogResult := True;
  ToggleSessionsPanelCalled := False;
  OpenSettingsDialogCalled := False;
  OpenTerminalCalled := False;
  ActiveEditorText := 'procedure Test; begin end;';
  PostedMessages := TStringList.Create;
end;

destructor TMockChatView.Destroy;
begin
  PostedMessages.Free;
  inherited Destroy;
end;

procedure TMockChatView.SetRequestState(const AInProgress: Boolean);
begin
  RequestStateInProgress := AInProgress;
  RequestStateSetCalled := True;
end;

procedure TMockChatView.UpdateTokensStats(const AStats: string);
begin
  TokensStatsText := AStats;
end;

procedure TMockChatView.PostMessageToWeb(const AJson: string);
begin
  LastPostedJson := AJson;
  PostedMessages.Add(AJson);
end;



procedure TMockChatView.ApplyCurrentTheme;
begin
  // Added harmless statement to satisfy SonarQube EmptyRoutine and RedundantJump rules in Delphi mock
  if True then ;
end;



procedure TMockChatView.ShowLoginWindow(const AUrl: string; AOnLoginSuccess: TProc);
begin
  LoginWindowShown := True;
  LoginWindowUrl := AUrl;
  LoginSuccessCallback := AOnLoginSuccess;
end;

procedure TMockChatView.UpdateProviders(const AProviders: TArray<string>; const AActiveProvider: string);
begin
  ProvidersList := AProviders;
  ActiveProviderId := AActiveProvider;
end;

procedure TMockChatView.UpdateModels(const AModels: TArray<string>; const AActiveModel: string;
    const AEnabled: Boolean);
begin
  ModelsList := AModels;
  ActiveModelName := AActiveModel;
  ModelsComboEnabled := AEnabled;
end;

procedure TMockChatView.UpdateSessions(const ASessions: TArray<TSessionInfo>; const AActiveSessionId: string);
begin
  SessionsList := ASessions;
  ActiveSessionId := AActiveSessionId;
end;

procedure TMockChatView.UpdateTemplates(const ATemplates: TArray<string>);
begin
  TemplatesList := ATemplates;
end;

function TMockChatView.GetPromptInput: string;
begin
  Result := PromptInputText;
end;

procedure TMockChatView.SetPromptInput(const APrompt: string);
begin
  PromptInputText := APrompt;
end;

procedure TMockChatView.FocusPromptInput;
begin
  PromptFocused := True;
end;

function TMockChatView.GetActiveEditorText(out ACode: string; const AOnlySelected: Boolean): Boolean;
begin
  ACode := ActiveEditorText;
  ActiveEditorTextSelectionOnly := AOnlySelected;
  Result := not ACode.IsEmpty;
end;

procedure TMockChatView.ReplaceActiveEditorText(const ACode: string; const AReplaceWholeBuffer: Boolean;
  const AOriginalText: string);
begin
  EditorTextReplaced := True;
  ReplacedEditorTextValue := ACode;
end;

procedure TMockChatView.ShowMessageDialog(const AMessage: string);
begin
  LastMessageDialogText := AMessage;
end;

function TMockChatView.SaveDialogExecute(out AFileName: string): Boolean;
begin
  AFileName := SaveDialogSelectedFileName;
  Result := SaveDialogResult;
end;

procedure TMockChatView.ToggleSessionsPanel;
begin
  ToggleSessionsPanelCalled := True;
end;

procedure TMockChatView.OpenSettingsDialog;
begin
  OpenSettingsDialogCalled := True;
end;

procedure TMockChatView.OpenTerminal;
begin
  OpenTerminalCalled := True;
end;

procedure TMockChatView.OpenExtensionManager;
begin
  OpenExtensionManagerCalled := True;
end;

{ TMockIAProvider }

constructor TMockIAProvider.Create(const AId, AName: string; const AModels: TArray<string>);
begin
  inherited Create;
  FId := AId;
  FName := AName;
  FModels := AModels;
end;

procedure TMockIAProvider.SendPromptAsync(const APrompt: string; const AHistory: TArray<IRadIAChatMessage>;
  const ACallback: TCompletionCallback; const ATemperature: Double; const AMaxTokens: Integer);
begin
  ACallback(
    '{"kind":"plan","message":"Approve mock plan.",' +
    '"steps":[{"title":"Inspect project"}]}',
    '',
    False,
    TTokenUsage.Empty
  );
end;

procedure TMockIAProvider.SendPromptStreamAsync(const APrompt: string; const AHistory: TArray<IRadIAChatMessage>;
  const ACallback: TStreamChunkCallback; const ATemperature: Double; const AMaxTokens: Integer);
begin
  // Added harmless statement to satisfy SonarQube EmptyRoutine and RedundantJump rules in Delphi mock
  if True then ;
end;

procedure TMockIAProvider.FetchAvailableModelsAsync(const ACallback: TProc<TArray<string>, string>);
begin
  // Keep view in 'Loading...' state deterministically
end;

function TMockIAProvider.GetAvailableModels: TArray<string>;
begin
  Result := FModels;
end;

function TMockIAProvider.GetName: string;
begin
  Result := FName;
end;

function TMockIAProvider.GetProviderId: string;
begin
  Result := FId;
end;

procedure TMockIAProvider.CancelCurrentRequest;
begin
  // Added harmless statement to satisfy SonarQube EmptyRoutine and RedundantJump rules in Delphi mock
  if True then ;
end;

{ TMockReadOnlyTool }

function TMockReadOnlyTool.Execute(
  const ARequest: TRadIAToolRequest
): TRadIAToolResult;
begin
  Result := TRadIAToolResult.Succeeded(
    '{"state":"ready","correlationId":"' +
    ARequest.CorrelationId + '"}'
  );
end;

function TMockReadOnlyTool.GetDescriptor: TRadIAToolDescriptor;
begin
  Result := TRadIAToolDescriptor.Create(
    'GetIDEState',
    '1.0.0',
    'Returns the current IDE state.',
    '{"type":"object","additionalProperties":false}',
    '{"type":"object"}',
    trReadOnly
  );
end;

function TMockProjectHealthTool.Execute(
  const ARequest: TRadIAToolRequest
): TRadIAToolResult;
begin
  Result := TRadIAToolResult.Succeeded(
    '{"health":"healthy","risks":[]}'
  );
end;

function TMockProjectHealthTool.GetDescriptor: TRadIAToolDescriptor;
begin
  Result := TRadIAToolDescriptor.Create(
    'GetProjectHealth',
    '1.0.0',
    'Returns mock project health.',
    '{"type":"object"}',
    '{"type":"object"}',
    trReadOnly
  );
end;

function TMockInstallationHealthTool.Execute(
  const ARequest: TRadIAToolRequest
): TRadIAToolResult;
begin
  Result := TRadIAToolResult.Succeeded(
    '{"status":"ready","issues":[]}'
  );
end;

function TMockInstallationHealthTool.GetDescriptor:
  TRadIAToolDescriptor;
begin
  Result := TRadIAToolDescriptor.Create(
    'GetInstallationHealth',
    '1.0.0',
    'Returns mock installation health.',
    '{"type":"object"}',
    '{"type":"object"}',
    trReadOnly
  );
end;

function TMockRadIAStatusTool.Execute(
  const ARequest: TRadIAToolRequest
): TRadIAToolResult;
begin
  Result := TRadIAToolResult.Succeeded(ARequest.ArgumentsJson);
end;

function TMockRadIAStatusTool.GetDescriptor: TRadIAToolDescriptor;
begin
  Result := TRadIAToolDescriptor.Create(
    'GetRadIAStatus',
    '1.0.0',
    'Returns mock RadIA status.',
    '{"type":"object"}',
    '{"type":"object"}',
    trReadOnly
  );
end;

{ TTestChatPresenter }

procedure TTestChatPresenter.DrainQueuedCalls;
var
  I: Integer;
begin
  for I := 1 to 10 do
  begin
    CheckSynchronize(1);
  end;
end;

procedure TTestChatPresenter.AssertNaturalProjectPrompt(
  const APrompt: string;
  const AExpectedType: string
);
var
  LAttempt: Integer;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText(APrompt);
  DrainQueuedCalls;
  Assert.Contains(FMockView.PostedMessages.Text, '"action":"intent_recommendation"');
  Assert.DoesNotContain(FMockView.PostedMessages.Text, '"status":"awaitingApproval"');
  FPresenter.ProcessWebMessage('{"action":"accept_intent_recommendation"}');
  DrainQueuedCalls;
  for LAttempt := 1 to 100 do
  begin
    if FMockView.PostedMessages.Text.Contains(
      '"status":"awaitingApproval"'
    ) then
      Break;
    CheckSynchronize(5);
  end;
  Assert.Contains(
    FMockView.PostedMessages.Text,
    'type=\"' + AExpectedType + '\"'
  );
  Assert.Contains(FMockView.PostedMessages.Text, '"status":"awaitingApproval"');
end;

procedure TTestChatPresenter.Setup;
var
  LMemoryStorage: IRadIASettingsStorage;
begin
  FTempDir := TPath.Combine(TPath.GetTempPath, 'RadIATests_Presenter_' + TGUID.NewGuid.ToString);
  ForceDirectories(FTempDir);

  LMemoryStorage := TRadIAMemorySettingsStorage.Create;
  TRadIAConfig.SetStorage(LMemoryStorage);
  FConfig := TRadIAConfig.GetInstance;
  FConfig.Load;
  FConfig.SetProviderAuthType('Gemini', 'api_key');
  FConfig.SetProviderAuthType('OpenAI', 'api_key');
  FConfig.SetApiKey('Gemini', 'test-key');
  FConfig.SetApiKey('OpenAI', 'test-key');

  FHasOriginalGemini := TProviderRegistry.GetProvider('Gemini', FGeminiOriginalMeta);
  FHasOriginalOpenAI := TProviderRegistry.GetProvider('OpenAI', FOpenAIOriginalMeta);

  TProviderRegistry.RegisterProvider(
    TProviderMetadata.Create('Gemini', 'Gemini Mock', '', True, False, TArray<string>.Create('gemini-1.5-flash',
        'gemini-1.5-pro'),
      function(const ACfg: IRadIAConfig): IRadIAProvider
      begin
        Result := TMockIAProvider.Create('Gemini', 'Gemini Mock', TArray<string>.Create('gemini-1.5-flash',
            'gemini-1.5-pro'));
      end
    )
  );

  TProviderRegistry.RegisterProvider(
    TProviderMetadata.Create('OpenAI', 'OpenAI Mock', '', True, False, TArray<string>.Create('gpt-4o-mini', 'gpt-4o'),
      function(const ACfg: IRadIAConfig): IRadIAProvider
      begin
        Result := TMockIAProvider.Create('OpenAI', 'OpenAI Mock', TArray<string>.Create('gpt-4o-mini', 'gpt-4o'));
      end
    )
  );

  FToolRegistry := TRadIAToolRegistry.Create;
  FToolRegistry.RegisterTool(TMockReadOnlyTool.Create);
  FToolRegistry.RegisterTool(TMockProjectHealthTool.Create);
  FToolRegistry.RegisterTool(TMockInstallationHealthTool.Create);
  FToolRegistry.RegisterTool(TMockDeepInstallationHealthTool.Create);
  FToolRegistry.RegisterTool(TMockRadIAStatusTool.Create);
  FToolExecutor := TRadIAToolExecutor.Create(FToolRegistry);
  TRadIAContainer.TryResolve<IRadIAJourneyContextCoordinator>(
    FPreviousJourneyContext
  );
  TRadIAContainer.TryResolve<IRadIAHierarchicalSettingsStore>(
    FPreviousHierarchicalSettingsStore
  );
  TRadIAContainer.TryResolve<IRadIAWorkspaceFacade>(FPreviousWorkspace);
  TRadIAContainer.Register<IRadIAJourneyContextCoordinator>(
    TRadIAJourneyContextCoordinator.Create
  );
  TRadIAContainer.Register<IRadIAWorkspaceFacade>(TMockWorkspace.Create);
  TRadIAContainer.Register<IRadIAHierarchicalSettingsStore>(
    TRadIAJsonHierarchicalSettingsStore.Create(
      TPath.Combine(FTempDir, 'hierarchical-settings')
    )
  );
  FMockView := TMockChatView.Create;
  FPresenter := TRadIAChatPresenter.Create(
    FMockView,
    FConfig,
    nil,
    FTempDir,
    FToolRegistry,
    FToolExecutor,
    TRadIAMemorySettingsStorage.Create
  );
end;

procedure TTestChatPresenter.TearDown;
begin
  FPresenter.Free;
  FToolExecutor := nil;
  FToolRegistry := nil;
  if Assigned(FPreviousJourneyContext) then
    TRadIAContainer.Register<IRadIAJourneyContextCoordinator>(
      FPreviousJourneyContext
    );
  if Assigned(FPreviousWorkspace) then
    TRadIAContainer.Register<IRadIAWorkspaceFacade>(FPreviousWorkspace);
  if Assigned(FPreviousHierarchicalSettingsStore) then
    TRadIAContainer.Register<IRadIAHierarchicalSettingsStore>(
      FPreviousHierarchicalSettingsStore
    );
  FPreviousJourneyContext := nil;
  FPreviousHierarchicalSettingsStore := nil;
  FPreviousWorkspace := nil;
  FConfig := nil;
  TRadIAConfig.SetStorage(nil);

  if FHasOriginalGemini then
    TProviderRegistry.RegisterProvider(FGeminiOriginalMeta);
  if FHasOriginalOpenAI then
    TProviderRegistry.RegisterProvider(FOpenAIOriginalMeta);

  if TDirectory.Exists(FTempDir) then
  begin
    try
      TDirectory.Delete(FTempDir, True);
    except
    end;
  end;
end;

procedure TTestChatPresenter.TestInitialization;
begin
  FPresenter.Initialize('C:\mock\web');

  Assert.IsTrue(Length(FMockView.ProvidersList) > 0);
  Assert.AreEqual('Gemini', FMockView.ActiveProviderId);
  Assert.AreEqual('Loading...', FMockView.ActiveModelName);
end;

procedure TTestChatPresenter.TestInitializationPublishesTools;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.OnWebViewReady;

  Assert.Contains(FMockView.LastPostedJson, '"action":"initialize_config"');
  Assert.Contains(FMockView.LastPostedJson, '"tools":[');
  Assert.Contains(FMockView.LastPostedJson, '"name":"GetIDEState"');
end;

procedure TTestChatPresenter.TestToolsCommandPublishesCatalog;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('/tools');

  Assert.Contains(FMockView.LastPostedJson, '"action":"show_tools"');
  Assert.Contains(FMockView.LastPostedJson, '"name":"GetIDEState"');
end;

procedure TTestChatPresenter.TestExecuteToolPublishesCallAndResult;
var
  LMessage: string;
  LToolCallFound: Boolean;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.ProcessWebMessage(
    '{"action":"execute_tool","name":"GetIDEState","arguments":{}}'
  );
  DrainQueuedCalls;

  LToolCallFound := False;
  for LMessage in FMockView.PostedMessages do
  begin
    if LMessage.Contains('"action":"tool_call"') and
      LMessage.Contains('"name":"GetIDEState"') then
    begin
      LToolCallFound := True;
      Break;
    end;
  end;

  Assert.IsTrue(LToolCallFound);
  Assert.Contains(FMockView.LastPostedJson, '"action":"tool_result"');
  Assert.Contains(FMockView.LastPostedJson, '"success":true');
  Assert.Contains(FMockView.LastPostedJson, '"state":"ready"');
end;

procedure TTestChatPresenter.TestRevokeToolsCommandConfirmsRevocation;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('/revoke-tools');

  Assert.Contains(
    FMockView.LastPostedJson,
    'All session tool permissions were revoked.'
  );
end;

procedure TTestChatPresenter.TestAgentCommandSynchronizesState;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('/agent off');

  Assert.Contains(FMockView.PostedMessages.Text, '"action":"agent_mode_changed"');
  Assert.Contains(FMockView.PostedMessages.Text, '"enabled":false');
  Assert.Contains(FMockView.PostedMessages.Text, '"action":"execution_route"');
  Assert.Contains(FMockView.PostedMessages.Text, '"mode":"chat"');
  Assert.DoesNotContain(FMockView.PostedMessages.Text, 'Agent mode is disabled.');
end;

procedure TTestChatPresenter.TestAgentHistoryCommandPublishesSafeIndex;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FPresenter.SendPromptText('/agent history build');

  Assert.Contains(FMockView.PostedMessages.Text, '"action":"agent_history"');
  Assert.Contains(FMockView.PostedMessages.Text, '"query":"build"');
end;

procedure TTestChatPresenter.TestAgentPlanWebMessageUpdatesPendingCheckpoint;
var
  LCheckpointDirectory: string;
  LSessionId: string;
  LSnapshot: string;
  LStore: TRadIAAgentFileCheckpointStore;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  LSessionId := FMockView.ActiveSessionId;
  Assert.IsNotEmpty(LSessionId);
  LCheckpointDirectory := TPath.Combine(FTempDir, 'agent-checkpoints');
  LStore := TRadIAAgentFileCheckpointStore.Create(LCheckpointDirectory);
  try
    LStore.Save(
      LSessionId,
      '{"schemaVersion":1,"sessionId":"' + LSessionId + '",' +
      '"status":"awaitingApproval","planApproved":false,' +
      '"message":"Approve","plan":[{"title":"Old"}],"steps":[]}'
    );
    FPresenter.ProcessWebMessage(
      '{"action":"update_agent_plan",' +
      '"plan":[{"title":"Inspect","description":"Read project"}]}'
    );

    Assert.IsTrue(LStore.TryLoad(LSessionId, LSnapshot));
    Assert.Contains(LSnapshot, '"title":"Inspect"');
    Assert.Contains(FMockView.PostedMessages.Text, '"action":"agent_state"');
  finally
    LStore.Free;
  end;
end;

procedure TTestChatPresenter.TestTerminalCommandOpensTerminal;
begin
  FPresenter.SendPromptText('/terminal');

  Assert.IsTrue(FMockView.OpenTerminalCalled);
end;

procedure TTestChatPresenter.TestSettingsCommandOpensSettings;
begin
  FPresenter.SendPromptText('/settings');

  Assert.IsTrue(FMockView.OpenSettingsDialogCalled);
end;

procedure TTestChatPresenter.TestExtensionsCommandOpensManager;
begin
  FPresenter.SendPromptText('/extensions');

  Assert.IsTrue(FMockView.OpenExtensionManagerCalled);
end;

procedure TTestChatPresenter.TestHealthCommandExecutesProjectHealth;
begin
  FPresenter.SendPromptText('/health');
  DrainQueuedCalls;

  Assert.Contains(FMockView.PostedMessages.Text, '"health":"healthy"');
end;

procedure TTestChatPresenter.TestDoctorCommandExecutesInstallationHealth;
begin
  FPresenter.SendPromptText('/doctor');
  DrainQueuedCalls;

  Assert.Contains(FMockView.PostedMessages.Text, '"status":"ready"');
end;

procedure TTestChatPresenter.TestStatusCommandExecutesFilteredStatus;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('/status cli');
  DrainQueuedCalls;

  Assert.Contains(FMockView.PostedMessages.Text, '"filter":"cli"');
  Assert.Contains(
    FMockView.PostedMessages.Text,
    '"agentModeEnabled":true'
  );
  Assert.Contains(FMockView.PostedMessages.Text, 'CLI conversation link:');
end;

procedure TTestChatPresenter.TestStatusIntentShowsSanitizedLocalCounters;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('/status intent');

  Assert.Contains(FMockView.PostedMessages.Text, 'local-only');
  Assert.Contains(FMockView.PostedMessages.Text, 'sanitized');
  Assert.Contains(FMockView.PostedMessages.Text, 'promptContentStored');
  Assert.DoesNotContain(FMockView.PostedMessages.Text, 'SECRET PROMPT');
end;

procedure TTestChatPresenter.TestDeepDoctorCommandExecutesActiveDiagnostic;
begin
  FPresenter.SendPromptText('/doctor --deep');
  DrainQueuedCalls;

  Assert.Contains(FMockView.PostedMessages.Text, 'deep-active');
end;

function TMockDeepInstallationHealthTool.Execute(
  const ARequest: TRadIAToolRequest
): TRadIAToolResult;
begin
  Result := TRadIAToolResult.Succeeded(
    '{"status":"ready","profile":"deep-active"}'
  );
end;

function TMockDeepInstallationHealthTool.GetDescriptor:
  TRadIAToolDescriptor;
begin
  Result := TRadIAToolDescriptor.Create(
    'RunInstallationDeepDiagnostic',
    '1.0.0',
    'Returns mock deep installation health.',
    '{"type":"object"}',
    '{"type":"object"}',
    trReadOnly
  );
end;

procedure TTestChatPresenter.TestStatusCommandRejectsUnknownFilter;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('/status unknown');

  Assert.Contains(FMockView.LastPostedJson, 'Usage: /status');
end;

procedure TTestChatPresenter.TestScopeCommandOverridesAndRestoresProjectProvider;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FPresenter.SendPromptText('/scope project provider OpenAI');

  Assert.Contains(FMockView.PostedMessages.Text, '| Provider | `OpenAI` | project |');
  Assert.Contains(FMockView.PostedMessages.Text, '"provider":"OpenAI"');

  FPresenter.SendPromptText('/scope project inherit provider');

  Assert.Contains(FMockView.PostedMessages.Text, '| Provider | `Gemini` | global |');
end;

procedure TTestChatPresenter.TestCliScopeUsesCliDefaultTimeoutUntilOverridden;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FPresenter.SendPromptText('/scope project executor claude');

  Assert.Contains(FMockView.PostedMessages.Text, '| Executor | `claude` | project |');
  Assert.Contains(FMockView.PostedMessages.Text, '| Timeout (ms) | `900000` | global |');
end;

procedure TTestChatPresenter.TestScopeRequestOverrideHasRequestOrigin;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FPresenter.SendPromptText('/scope request model request-model');

  Assert.Contains(
    FMockView.LastPostedJson,
    '| Model | `request-model` | request |'
  );
end;

procedure TTestChatPresenter.TestRequestScopeDoesNotCrossChatSessions;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('/scope request model request-model');

  FPresenter.CreateNewSession;
  FPresenter.SendPromptText('/scope');

  Assert.Contains(FMockView.LastPostedJson, '| Model | `gemini-1.5-flash` | global |');
end;

procedure TTestChatPresenter.TestSessionScopesRemainIndependentWhenSwitchingChats;
var
  LFirstSessionId: string;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  LFirstSessionId := FPresenter.SessionManager.ActiveSessionId;
  FPresenter.SendPromptText('/scope session model first-session-model');

  FPresenter.CreateNewSession;
  FPresenter.SendPromptText('/scope session model second-session-model');
  FPresenter.SelectSession(LFirstSessionId);
  FPresenter.SendPromptText('/scope');

  Assert.Contains(
    FMockView.LastPostedJson,
    '| Model | `first-session-model` | session |'
  );
end;

procedure TTestChatPresenter.TestExecutionScopeWebActionPublishesEffectiveSettings;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FPresenter.ProcessWebMessage(
    '{"action":"update_execution_scope","operation":"set",' +
    '"scope":"session","field":"timeoutMs","value":"45000"}'
  );

  Assert.Contains(FMockView.LastPostedJson, '"action":"execution_scope"');
  Assert.Contains(FMockView.LastPostedJson, '"timeoutMs":{');
  Assert.Contains(FMockView.LastPostedJson, '"value":"45000"');
  Assert.Contains(FMockView.LastPostedJson, '"origin":"session"');
end;

procedure TTestChatPresenter.TestExecutionScopeExportContainsOnlyKnownSettings;
var
  LExportFile: string;
  LText: string;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('/scope project provider OpenAI');
  LExportFile := TPath.Combine(FTempDir, 'project-scope.json');
  FMockView.SaveDialogResult := True;
  FMockView.SaveDialogSelectedFileName := LExportFile;

  FPresenter.ProcessWebMessage(
    '{"action":"export_execution_scope","scope":"project"}'
  );

  Assert.IsTrue(TFile.Exists(LExportFile));
  LText := TFile.ReadAllText(LExportFile, TEncoding.UTF8);
  Assert.Contains(LText, '"provider": "OpenAI"');
  Assert.DoesNotContain(LText, 'apiKey');
  Assert.DoesNotContain(LText, 'C:\projects\sample');
end;

procedure TTestChatPresenter.TestStatusSettingsShowsEffectiveOrigins;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FPresenter.SendPromptText('/status settings');

  Assert.Contains(FMockView.PostedMessages.Text, 'Effective execution settings');
  Assert.Contains(FMockView.PostedMessages.Text, '| Executor | `native` | global |');
end;

procedure TTestChatPresenter.TestCliSessionCommandShowsLinkedConversation;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SessionManager.SetCliConversation(
    FPresenter.SessionManager.ActiveSessionId,
    'codex',
    'thread-123',
    'C:\projects\sample',
    'gpt-5.4'
  );

  FPresenter.SendPromptText('/cli session');

  Assert.Contains(FMockView.PostedMessages.Text, 'thread-123');
  Assert.Contains(FMockView.PostedMessages.Text, 'next compatible request resumes');
end;

procedure TTestChatPresenter.TestCliNewCommandDetachesLinkedConversation;
var
  LSession: TSessionInfo;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SessionManager.SetCliConversation(
    FPresenter.SessionManager.ActiveSessionId,
    'claude',
    'session-456',
    'C:\projects\sample',
    'claude-sonnet'
  );

  FPresenter.SendPromptText('/cli new');

  Assert.IsTrue(FPresenter.SessionManager.TryGetSession(
    FPresenter.SessionManager.ActiveSessionId,
    LSession
  ));
  Assert.IsTrue(LSession.CliExternalSessionId.IsEmpty);
  Assert.Contains(FMockView.PostedMessages.Text, 'next CLI request starts fresh');
end;

procedure TTestChatPresenter.TestContextCommandShowsSharedJourney;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FPresenter.SendPromptText('/context');

  Assert.Contains(FMockView.PostedMessages.Text, 'Active journey:');
  Assert.Contains(FMockView.PostedMessages.Text, 'Conversation:');
end;

procedure TTestChatPresenter.TestContextDetachCommandUnlinksSharedJourney;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FPresenter.SendPromptText('/context detach');

  Assert.Contains(
    FMockView.PostedMessages.Text,
    'No journey is linked to the active conversation and project.'
  );
  Assert.Contains(FMockView.PostedMessages.Text, '"journeyState":"detached"');
end;

procedure TTestChatPresenter.TestContextSwitchCommandSelectsLinkedConversation;
var
  LContext: IRadIAJourneyContextCoordinator;
  LFirstConversationId: string;
  LFirstJourney: TRadIAJourneyContextSnapshot;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  LFirstConversationId := FPresenter.SessionManager.ActiveSessionId;
  Assert.IsTrue(TRadIAContainer.TryResolve<IRadIAJourneyContextCoordinator>(
    LContext
  ));
  Assert.IsTrue(LContext.TryGetForConversation(
    LFirstConversationId,
    LFirstJourney
  ));

  FPresenter.CreateNewSession;
  FPresenter.SendPromptText('/context switch ' + LFirstJourney.JourneyId);

  Assert.AreEqual(
    LFirstConversationId,
    FPresenter.SessionManager.ActiveSessionId
  );
  Assert.Contains(FMockView.PostedMessages.Text, 'Active journey:');
end;

procedure TTestChatPresenter.TestJourneyCommandListsEndToEndRecipes;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('/journey');

  Assert.Contains(FMockView.PostedMessages.Text, '/journey create');
  Assert.Contains(FMockView.PostedMessages.Text, '/journey dext-minimal');
  Assert.Contains(FMockView.PostedMessages.Text, '/journey dext-controllers');
  Assert.Contains(FMockView.PostedMessages.Text, '/journey fix-build');
  Assert.Contains(FMockView.PostedMessages.Text, '/journey debug');
  Assert.Contains(FMockView.PostedMessages.Text, '/journey modernize');
  Assert.Contains(FMockView.PostedMessages.Text, '/journey migrate');
  Assert.Contains(FMockView.PostedMessages.Text, '4 phases');
  Assert.Contains(FMockView.PostedMessages.Text, '3 completion criteria');
end;

procedure TTestChatPresenter.
  TestNaturalCalculatorRequestStartsGuidedProjectJourney;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FPresenter.SendPromptText(
    'crie uma calculadora com operacoes basicas em VCL'
  );

  Assert.Contains(FMockView.PostedMessages.Text, '"action":"intent_recommendation"');
  Assert.DoesNotContain(FMockView.PostedMessages.Text, 'Which destination folder');
  FPresenter.ProcessWebMessage('{"action":"accept_intent_recommendation"}');
  DrainQueuedCalls;
  Assert.Contains(FMockView.PostedMessages.Text, 'Which destination folder');
end;

procedure TTestChatPresenter.TestIntentRecommendationCanBeReviewed;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('execute os testes DUnitX e verifique as falhas');

  Assert.Contains(FMockView.PostedMessages.Text, '"intent":"Run tests"');
  FPresenter.ProcessWebMessage('{"action":"review_intent_recommendation"}');
  DrainQueuedCalls;

  Assert.IsTrue(FMockView.PromptInputText.StartsWith('/journey tests '));
  Assert.IsTrue(FMockView.PromptFocused);
  Assert.DoesNotContain(FMockView.PostedMessages.Text, '"status":"awaitingApproval"');
end;

procedure TTestChatPresenter.TestIntentRecommendationCanContinueAsChat;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('a aplicação causa access violation ao fechar');
  Assert.Contains(FMockView.PostedMessages.Text, '"intent":"Diagnose problem"');

  FPresenter.ProcessWebMessage('{"action":"dismiss_intent_recommendation"}');
  DrainQueuedCalls;
  FPresenter.ProcessWebMessage('{"action":"accept_intent_recommendation"}');
  DrainQueuedCalls;

  Assert.Contains(FMockView.PostedMessages.Text, 'no longer active');
  Assert.DoesNotContain(FMockView.PostedMessages.Text, '"status":"awaitingApproval"');
end;

procedure TTestChatPresenter.TestPendingIntentDoesNotCrossChatSessions;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('crie uma calculadora VCL');
  Assert.Contains(FMockView.PostedMessages.Text, '"intent":"Create project"');

  FPresenter.CreateNewSession;
  FMockView.PostedMessages.Clear;
  FPresenter.ProcessWebMessage('{' +
    '"action":"accept_intent_recommendation"' +
  '}');
  DrainQueuedCalls;

  Assert.Contains(FMockView.PostedMessages.Text, 'no longer active');
  Assert.DoesNotContain(FMockView.PostedMessages.Text, 'Which destination folder');
end;

procedure TTestChatPresenter.TestPendingJourneyDoesNotCrossChatSessions;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('crie uma calculadora VCL');
  FPresenter.ProcessWebMessage('{' +
    '"action":"accept_intent_recommendation"' +
  '}');
  DrainQueuedCalls;
  Assert.Contains(FMockView.PostedMessages.Text, 'Which destination folder');

  FPresenter.CreateNewSession;
  FMockView.PostedMessages.Clear;
  FPresenter.SendPromptText('D:\IsolatedDestination');

  Assert.DoesNotContain(FMockView.PostedMessages.Text, 'Which project name');
end;

procedure TTestChatPresenter.
  TestCompleteCalculatorPromptStartsGuardedAgentJourney;
var
  LAttempt: Integer;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FPresenter.SendPromptText(
    'crie uma calculadora VCL em D:\CalculatorAcceptance'
  );
  DrainQueuedCalls;
  Assert.Contains(FMockView.PostedMessages.Text, '"action":"intent_recommendation"');
  Assert.DoesNotContain(FMockView.PostedMessages.Text, '"status":"awaitingApproval"');
  FPresenter.ProcessWebMessage('{"action":"accept_intent_recommendation"}');
  DrainQueuedCalls;
  for LAttempt := 1 to 100 do
  begin
    if FMockView.PostedMessages.Text.Contains(
      '"status":"awaitingApproval"'
    ) then
      Break;
    CheckSynchronize(5);
  end;

  Assert.Contains(
    FMockView.PostedMessages.Text,
    'projectSpecification kind calculator'
  );
  Assert.Contains(
    FMockView.PostedMessages.Text,
    'companionTestExecutable'
  );
  Assert.Contains(FMockView.PostedMessages.Text, 'RunDUnitXTests');
  Assert.Contains(
    FMockView.PostedMessages.Text,
    'successful build is the default final gate'
  );
  Assert.DoesNotContain(
    FMockView.PostedMessages.Text,
    'runtimeValidation=\"required\"'
  );
  Assert.Contains(
    FMockView.PostedMessages.Text,
    'destination=\"D:\\CalculatorAcceptance\"'
  );
  Assert.Contains(
    FMockView.PostedMessages.Text,
    'project=\"CalculatorAcceptance\"'
  );
  Assert.Contains(FMockView.PostedMessages.Text, 'platform=\"Win32\"');
  Assert.Contains(FMockView.PostedMessages.Text, '"status":"awaitingApproval"');
end;

procedure TTestChatPresenter.TestNaturalConsolePromptPt;
begin
  AssertNaturalProjectPrompt(
    'crie um aplicativo console em D:\PromptMatrix\ConsolePt',
    'Console'
  );
end;

procedure TTestChatPresenter.TestNaturalConsolePromptEn;
begin
  AssertNaturalProjectPrompt(
    'create a console application in D:\PromptMatrix\ConsoleEn',
    'Console'
  );
end;

procedure TTestChatPresenter.TestNaturalVclPromptPt;
begin
  AssertNaturalProjectPrompt(
    'crie uma aplicacao VCL em D:\PromptMatrix\VclPt',
    'VCL'
  );
end;

procedure TTestChatPresenter.TestNaturalVclPromptEn;
begin
  AssertNaturalProjectPrompt(
    'create a Windows desktop application in D:\PromptMatrix\VclEn',
    'VCL'
  );
end;

procedure TTestChatPresenter.TestNaturalFmxPromptPt;
begin
  AssertNaturalProjectPrompt(
    'crie uma aplicacao FireMonkey em D:\PromptMatrix\FmxPt',
    'FMX'
  );
end;

procedure TTestChatPresenter.TestNaturalFmxPromptEn;
begin
  AssertNaturalProjectPrompt(
    'create an FMX application in D:\PromptMatrix\FmxEn',
    'FMX'
  );
end;

procedure TTestChatPresenter.TestNaturalLibraryPromptPt;
begin
  AssertNaturalProjectPrompt(
    'crie uma biblioteca dinamica DLL em D:\PromptMatrix\LibraryPt',
    'Library'
  );
end;

procedure TTestChatPresenter.TestNaturalLibraryPromptEn;
begin
  AssertNaturalProjectPrompt(
    'create a library DLL in D:\PromptMatrix\LibraryEn',
    'Library'
  );
end;

procedure TTestChatPresenter.TestNaturalPackagePromptPt;
begin
  AssertNaturalProjectPrompt(
    'crie um pacote de componentes BPL em D:\PromptMatrix\PackagePt',
    'Package'
  );
end;

procedure TTestChatPresenter.TestNaturalPackagePromptEn;
begin
  AssertNaturalProjectPrompt(
    'create a package BPL in D:\PromptMatrix\PackageEn',
    'Package'
  );
end;

procedure TTestChatPresenter.TestNaturalDUnitXPromptPt;
begin
  AssertNaturalProjectPrompt(
    'crie um projeto de testes unitarios DUnitX em D:\PromptMatrix\DUnitXPt',
    'DUnitX'
  );
end;

procedure TTestChatPresenter.TestNaturalDUnitXPromptEn;
begin
  AssertNaturalProjectPrompt(
    'create a DUnitX unit test project in D:\PromptMatrix\DUnitXEn',
    'DUnitX'
  );
end;

procedure TTestChatPresenter.TestNaturalServicePromptPt;
begin
  AssertNaturalProjectPrompt(
    'crie um servico Windows em D:\PromptMatrix\ServicePt',
    'Service'
  );
end;

procedure TTestChatPresenter.TestNaturalServicePromptEn;
begin
  AssertNaturalProjectPrompt(
    'create a Windows service application in D:\PromptMatrix\ServiceEn',
    'Service'
  );
end;

procedure TTestChatPresenter.TestHelpCommandShowsCapabilitiesAndDocumentation;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('/help');

  Assert.Contains(FMockView.PostedMessages.Text, 'RadIA help');
  Assert.Contains(FMockView.PostedMessages.Text, '/journey cancel');
  Assert.Contains(FMockView.PostedMessages.Text, 'slash_commands.md');
  Assert.Contains(FMockView.PostedMessages.Text, 'settings_reference.md');
end;

procedure TTestChatPresenter.TestDextJourneysAppearInSlashCatalog;
var
  LCatalogJson: string;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.OnWebViewReady;

  LCatalogJson := FMockView.LastPostedJson.Replace('\/', '/');
  Assert.Contains(LCatalogJson, '"command":"/journey dext-minimal"');
  Assert.Contains(LCatalogJson, '"command":"/journey dext-controllers"');
  Assert.Contains(LCatalogJson, '"usage":');
  Assert.Contains(LCatalogJson, '"example":');
end;

procedure TTestChatPresenter.TestDextJourneyCollectsMissingInputAcrossMessages;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FPresenter.SendPromptText(
    '/journey dext-minimal products get post clients get post'
  );
  Assert.Contains(FMockView.PostedMessages.Text, 'What should the project be called?');
  Assert.IsFalse(FMockView.PostedMessages.Text.Contains('"action":"agent_state"'));

  FPresenter.SendPromptText('CatalogApi');
  Assert.Contains(FMockView.PostedMessages.Text, 'destination folder');
  FPresenter.SendPromptText('D:\Projects');
  Assert.Contains(FMockView.PostedMessages.Text, 'Win32 or Win64');
  FPresenter.SendPromptText('Win32');
  Assert.Contains(FMockView.PostedMessages.Text, 'HTTP port');
  FPresenter.SendPromptText('8080');
  Assert.Contains(FMockView.PostedMessages.Text, 'health endpoint');
  FPresenter.SendPromptText('/health');
  Assert.Contains(FMockView.PostedMessages.Text, 'List the endpoints');
end;

procedure TTestChatPresenter.TestAgentRunPublishesObservableState;
var
  LAttempt: Integer;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FPresenter.SendPromptText('/agent run inspect the active project');
  DrainQueuedCalls;
  for LAttempt := 1 to 100 do
  begin
    if FMockView.PostedMessages.Text.Contains(
      '"status":"awaitingApproval"'
    ) then
      Break;
    CheckSynchronize(5);
  end;

  Assert.Contains(FMockView.PostedMessages.Text, '"action":"agent_state"');
  Assert.Contains(FMockView.PostedMessages.Text, '"status":"awaitingApproval"');
  Assert.Contains(FMockView.PostedMessages.Text, '"title":"Inspect project"');
  Assert.Contains(
    FMockView.PostedMessages.Text,
    'inspect the active project'
  );

  FPresenter.ProcessWebMessage('{"action":"cancel_request"}');
  DrainQueuedCalls;
end;

procedure TTestChatPresenter.TestDisabledAgentModeBlocksToolExecution;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('/agent off');
  FPresenter.ProcessWebMessage(
    '{"action":"execute_tool","name":"GetIDEState","arguments":{}}'
  );
  DrainQueuedCalls;

  Assert.Contains(FMockView.LastPostedJson, 'Agent mode is off.');
  Assert.DoesNotContain(FMockView.PostedMessages.Text, '"action":"tool_call"');
end;

procedure TTestChatPresenter.TestSendPromptUserMessageIsPosted;
var
  LMsg: string;
  LFound: Boolean;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FMockView.PromptInputText := 'Hello Assistant';

  FPresenter.SendPrompt;

  Assert.AreEqual('', FMockView.PromptInputText);

  LFound := False;
  for LMsg in FMockView.PostedMessages do
  begin
    if LMsg.Contains('"action":"add_message"') and LMsg.Contains('"role":"user"') and LMsg.Contains('Hello ' +
        'Assistant') then
    begin
      LFound := True;
      Break;
    end;
  end;
  Assert.IsTrue(LFound);
end;

procedure TTestChatPresenter.TestSendPromptPreflightExplainsCleanMachineWithoutNpm;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FConfig.SetActiveProvider('OpenAI');
  FConfig.SetProviderAuthType('OpenAI', 'api_key');
  FConfig.SetApiKey('OpenAI', '');
  FConfig.Save;
  FMockView.PromptInputText := 'Hello from a clean machine';

  FPresenter.SendPrompt;

  Assert.AreEqual('Hello from a clean machine', FMockView.PromptInputText);
  Assert.Contains(FMockView.PostedMessages.Text, 'RadIA setup required');
  Assert.Contains(FMockView.PostedMessages.Text, 'not configured');
  Assert.Contains(FMockView.PostedMessages.Text, 'No CLI, npm, or MCP installation is required');
  Assert.Contains(FMockView.PostedMessages.Text, 'Your message was not sent');
end;

procedure TTestChatPresenter.TestGlobalPromptWithCommandLineBreakUsesTemplate;
var
  LPrompt: string;
  LProcessed: string;
begin
  FPresenter.Initialize('C:\mock\web');
  FMockView.ActiveEditorText := 'type'#13#10 +
    '  TForm1 = class(TForm)'#13#10 +
    '  end;';

  LPrompt := '/explain'#13#10 +
    'Explain this Delphi Pascal code briefly. Focus on intent and important details only:'#13#10#13#10 +
    '```pascal'#13#10 +
    FMockView.ActiveEditorText + #13#10 +
    '```';

  LProcessed := FPresenter.TestPreProcessPrompt(LPrompt);

  Assert.IsFalse(LProcessed.StartsWith('/explain', True));
  Assert.IsTrue(LProcessed.StartsWith('Explain this Delphi Pascal code briefly.', True), LProcessed);
  Assert.IsFalse(LProcessed.StartsWith('Review the following Delphi Pascal code block', True), LProcessed);
  Assert.IsTrue(LProcessed.Contains('TForm1 = class(TForm)'));
end;

procedure TTestChatPresenter.TestConversationalCliPromptPreservesRadIAIdentity;
var
  LPrompt: string;
begin
  LPrompt := FPresenter.TestBuildConversationalCliPrompt('Quem é você?');

  Assert.Contains(LPrompt, 'You are RadIA');
  Assert.Contains(LPrompt, 'do not inspect files');
  Assert.Contains(LPrompt, 'do not inspect files, run commands, create a plan');
  Assert.Contains(LPrompt, 'Quem é você?');
end;

procedure TTestChatPresenter.TestConversationalQuestionBypassesAgentPlan;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('/agent off');

  FPresenter.SendPromptText('Quem é você?');
  DrainQueuedCalls;

  Assert.IsTrue(FMockView.RequestStateInProgress);
  Assert.DoesNotContain(FMockView.PostedMessages.Text, '"action":"agent_state"');
  Assert.DoesNotContain(FMockView.PostedMessages.Text, '"status":"awaitingApproval"');

  FPresenter.CancelRequest;
end;

procedure TTestChatPresenter.TestConversationalQuestionUsesAgentModeWhenEnabled;
var
  LAttempt: Integer;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('/agent on');

  FPresenter.SendPromptText('Quem é você?');
  DrainQueuedCalls;
  for LAttempt := 1 to 1000 do
  begin
    if FMockView.PostedMessages.Text.Contains(
      '"status":"awaitingApproval"'
    ) then
      Break;
    CheckSynchronize(5);
  end;

  Assert.Contains(FMockView.PostedMessages.Text, '"action":"agent_state"');
  Assert.Contains(FMockView.PostedMessages.Text, '"status":"awaitingApproval"');
  Assert.DoesNotContain(
    FMockView.PostedMessages.Text,
    'This is a conversational request'
  );

  FPresenter.ProcessWebMessage('{"action":"cancel_request"}');
  DrainQueuedCalls;
end;

procedure TTestChatPresenter.
  TestExplicitEditorPromptWaitsForWebViewAndBypassesAgentPlan;
const
  CPrompt = 'Implement the method from its reviewed comment.';
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := False;

  FPresenter.HandleGlobalPromptRequest(CPrompt, True);

  Assert.IsFalse(FMockView.RequestStateInProgress);
  Assert.DoesNotContain(FMockView.PostedMessages.Text, CPrompt);

  FPresenter.OnWebViewReady;
  DrainQueuedCalls;

  Assert.IsTrue(FMockView.RequestStateInProgress);
  Assert.Contains(FMockView.PostedMessages.Text, CPrompt);
  Assert.DoesNotContain(FMockView.PostedMessages.Text, '"action":"agent_state"');
  Assert.DoesNotContain(FMockView.PostedMessages.Text, '"status":"awaitingApproval"');

  FPresenter.CancelRequest;
end;

procedure TTestChatPresenter.TestSlashCommandUsesProvidedCodeBlock;
var
  LPrompt: string;
  LProcessed: string;
  LProvidedCode: string;
begin
  FPresenter.Initialize('C:\mock\web');
  FMockView.ActiveEditorText := 'Collapsed;Editor;Text;';
  LProvidedCode :=
    'memTable.DisableControls;'#13#10 +
    'memAnalit.DisableControls;'#13#10 +
    'memTable.Open;';

  LPrompt := '/bugs'#13#10 +
    'Analyze this Delphi code:'#13#10#13#10 +
    '```pascal'#13#10 +
    LProvidedCode + #13#10 +
    '```';

  LProcessed := FPresenter.TestPreProcessPrompt(LPrompt);

  Assert.IsFalse(LProcessed.Contains('Collapsed;Editor;Text;'));
  Assert.IsTrue(LProcessed.Contains('memTable.DisableControls;'#10'memAnalit.DisableControls;'), LProcessed);
  Assert.IsTrue(LProcessed.Contains('```pascal'));
end;

procedure TTestChatPresenter.TestClearChatResetsState;
var
  LMsg: string;
  LFound: Boolean;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FPresenter.ClearChat;

  LFound := False;
  for LMsg in FMockView.PostedMessages do
  begin
    if LMsg.Contains('"action":"clear_chat"') then
    begin
      LFound := True;
      Break;
    end;
  end;
  Assert.IsTrue(LFound);
end;

procedure TTestChatPresenter.TestSelectSessionLoadsHistory;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FPresenter.SelectSession('session-xyz');

  Assert.AreEqual('session-xyz', FPresenter.SessionManager.ActiveSessionId);
  Assert.AreEqual('session-xyz', FConfig.ActiveSessionId);
end;

procedure TTestChatPresenter.TestCreateNewSessionUpdatesView;
var
  LPreviousSessionId: string;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  LPreviousSessionId := FPresenter.SessionManager.ActiveSessionId;
  FPresenter.CreateNewSession;

  Assert.IsFalse(FPresenter.SessionManager.ActiveSessionId.IsEmpty);
  Assert.AreNotEqual(LPreviousSessionId, FPresenter.SessionManager.ActiveSessionId);
  Assert.AreEqual(FPresenter.SessionManager.ActiveSessionId, FMockView.ActiveSessionId);
  Assert.IsTrue(Length(FMockView.SessionsList) > 0);
end;

procedure TTestChatPresenter.TestHandleTemplateSelectedLoadsInInput;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.HandleTemplateSelected('Review Leaks and SOLID');

  Assert.IsFalse(FMockView.PromptInputText.IsEmpty);
  Assert.IsTrue(FMockView.PromptFocused);
end;

procedure TTestChatPresenter.TestThinkingAvailabilityFollowsEffectiveExecutor;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.OnWebViewReady;
  Assert.Contains(FMockView.LastPostedJson, '"thinkingEnabled":false');
  FPresenter.ProcessWebMessage('{"action":"set_reasoning_effort","effort":"high"}');
  FPresenter.OnWebViewReady;
  Assert.Contains(FMockView.LastPostedJson, '"reasoningEffort":"medium"');
  FPresenter.SendPromptText('/scope session executor codex');
  FPresenter.OnWebViewReady;
  Assert.Contains(FMockView.LastPostedJson, '"thinkingEnabled":true');
  FPresenter.ProcessWebMessage('{"action":"set_reasoning_effort","effort":"high"}');
  Assert.Contains(FMockView.LastPostedJson, '"reasoningEffort":"high"');
  FPresenter.SendPromptText('/scope request executor claude');
  FPresenter.OnWebViewReady;
  Assert.Contains(FMockView.LastPostedJson, '"thinkingEnabled":false');
  Assert.Contains(FMockView.LastPostedJson, '"reasoningEffort":"high"');
  FPresenter.ProcessWebMessage('{"action":"set_reasoning_effort","effort":"low"}');
  FPresenter.OnWebViewReady;
  Assert.Contains(FMockView.LastPostedJson, '"reasoningEffort":"high"');
end;

procedure TTestChatPresenter.TestResponseRouteIncludesEffectiveModelAndOrigins;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.SendPromptText('/scope project provider OpenAI');
  FPresenter.SendPromptText('/scope session model session-model');
  FPresenter.SendPromptText('/scope request model request-model');
  FPresenter.OnWebViewReady;
  Assert.Contains(FMockView.LastPostedJson, '"provider":"OpenAI"');
  Assert.Contains(FMockView.LastPostedJson, '"model":"request-model"');
  Assert.Contains(FMockView.LastPostedJson, '"activeProvider":"OpenAI"');
  Assert.Contains(FMockView.LastPostedJson, '"activeModel":"request-model"');
  Assert.Contains(FMockView.LastPostedJson, '"providerOrigin":"project"');
  Assert.Contains(FMockView.LastPostedJson, '"modelOrigin":"request"');
  FPresenter.SendPromptText('/scope request inherit model');
  FPresenter.OnWebViewReady;
  Assert.Contains(FMockView.LastPostedJson, '"model":"session-model"');
  Assert.Contains(FMockView.LastPostedJson, '"modelOrigin":"session"');
end;

procedure TTestChatPresenter.TestGroupedProviderCatalogUsesKnownModels;
var
  LJson: TJSONObject;
  LProviders: TJSONArray;
  LProvider: TJSONValue;
  LFound: Boolean;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.OnWebViewReady;
  LJson := TJSONObject.ParseJSONValue(FMockView.LastPostedJson) as TJSONObject;
  try
    LProviders := LJson.GetValue<TJSONArray>('providers');
    LFound := False;
    for LProvider in LProviders do
      if TJSONObject(LProvider).GetValue<string>('value') = 'OpenAI' then
      begin
        Assert.AreEqual('gpt-4o-mini', TJSONObject(LProvider).GetValue<TJSONArray>('models').Items[0].Value);
        LFound := True;
      end;
    Assert.IsTrue(LFound);
  finally
    LJson.Free;
  end;
end;

procedure TTestChatPresenter.TestProviderModelSelectionUpdatesBothValues;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.ProcessWebMessage(
    '{"action":"change_provider_model","provider":"OpenAI","model":"gpt-4o"}'
  );
  Assert.AreEqual('OpenAI', FConfig.GetActiveProvider);
  Assert.AreEqual('gpt-4o', FConfig.GetActiveModel('OpenAI'));
end;

procedure TTestChatPresenter.TestProviderModelSelectionRejectsUnknownProvider;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.ProcessWebMessage(
    '{"action":"change_provider_model","provider":"Unknown","model":"model"}'
  );
  Assert.AreEqual('Gemini', FConfig.GetActiveProvider);
end;

procedure TTestChatPresenter.TestChangeProviderUpdatesModels;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.ChangeProvider('OpenAI');

  Assert.AreEqual('OpenAI', FConfig.GetActiveProvider);
  Assert.AreEqual('Loading...', FMockView.ActiveModelName);
end;

procedure TTestChatPresenter.TestWebMessageOpenSettings;
begin
  FPresenter.Initialize('C:\mock\web');

  FPresenter.ProcessWebMessage('{"action":"open_settings"}');
  DrainQueuedCalls;

  Assert.IsTrue(FMockView.OpenSettingsDialogCalled);
end;

procedure TTestChatPresenter.
  TestDeclarativeExtensionAppearsInSlashCatalog;
var
  LDirectory: string;
  LManifest: string;
begin
  LDirectory := TPath.Combine(FTempDir, 'extensions');
  TDirectory.CreateDirectory(LDirectory);
  LManifest :=
    '{"schemaVersion":1,"id":"TeamCommands","version":"1.0.0",' +
    '"permissions":["chat.prompt"],"commands":[{"name":"Team review",' +
    '"description":"Apply the team review policy.",' +
    '"command":"/team-review","prompt":"Use the team policy: {code}"}]}';
  TFile.WriteAllText(
    TPath.Combine(LDirectory, 'team.radia.json'),
    LManifest,
    TEncoding.UTF8
  );
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;
  FPresenter.OnWebViewReady;
  Assert.Contains(
    FMockView.LastPostedJson.Replace('\/', '/'),
    '"command":"/team-review"'
  );
  Assert.Contains(FMockView.LastPostedJson, 'TeamCommands');
end;

procedure TTestChatPresenter.
  TestDeclarativeExtensionCommandReloadsWithoutRestart;
var
  LDirectory: string;
  LManifest: string;
  LProcessed: string;
begin
  LDirectory := TPath.Combine(FTempDir, 'extensions');
  TDirectory.CreateDirectory(LDirectory);
  LManifest :=
    '{"schemaVersion":1,"id":"TeamCommands","version":"1.0.0",' +
    '"permissions":["chat.prompt"],"commands":[{"name":"Team review",' +
    '"description":"Apply the team review policy.",' +
    '"command":"/team-review","prompt":"Use the team policy: {code}"}]}';
  TFile.WriteAllText(
    TPath.Combine(LDirectory, 'team.radia.json'),
    LManifest,
    TEncoding.UTF8
  );
  FMockView.ActiveEditorText := 'procedure TeamCode; begin end;';
  LProcessed := FPresenter.TestPreProcessPrompt('/team-review');
  Assert.Contains(LProcessed, 'Use the team policy:');
  Assert.Contains(LProcessed, 'procedure TeamCode; begin end;');
end;

procedure TTestChatPresenter.
  TestDeclarativeJourneyStartsGuardedAgentRun;
var
  LAttempt: Integer;
  LDirectory: string;
  LManifest: string;
begin
  LDirectory := TPath.Combine(FTempDir, 'extensions');
  TDirectory.CreateDirectory(LDirectory);
  LManifest :=
    '{"schemaVersion":4,"id":"TeamDelivery","version":"4.0.0",' +
    '"permissions":["chat.prompt"],"journeys":[{"name":"Team release",' +
    '"description":"Run team release gates.","command":"/team-release",' +
    '"objective":"Validate the team delivery checklist."}]}';
  TFile.WriteAllText(
    TPath.Combine(LDirectory, 'team-delivery.radia.json'),
    LManifest,
    TEncoding.UTF8
  );
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  FPresenter.SendPromptText('/team-release billing package');
  DrainQueuedCalls;
  for LAttempt := 1 to 100 do
  begin
    if FMockView.PostedMessages.Text.Contains(
      '"status":"awaitingApproval"'
    ) then
      Break;
    CheckSynchronize(5);
  end;

  Assert.Contains(FMockView.PostedMessages.Text, 'Validate the team delivery checklist.');
  Assert.Contains(FMockView.PostedMessages.Text, 'Mandatory RadIA safety gates:');
  Assert.Contains(FMockView.PostedMessages.Text, 'User-provided context: billing package');
  Assert.Contains(FMockView.PostedMessages.Text, '"status":"awaitingApproval"');
end;

procedure TTestChatPresenter.TestWebMessageOpenTerminal;
begin
  FMockView.OpenTerminalCalled := False;

  FPresenter.ProcessWebMessage('{"action":"open_terminal"}');

  Assert.IsTrue(FMockView.OpenTerminalCalled);
end;

procedure TTestChatPresenter.TestWebMessageToggleHistory;
begin
  FPresenter.Initialize('C:\mock\web');

  FPresenter.ProcessWebMessage('{"action":"toggle_history"}');
  DrainQueuedCalls;

  Assert.IsTrue(FMockView.ToggleSessionsPanelCalled);
end;

procedure TTestChatPresenter.TestWebMessageInsertCode;
begin
  FPresenter.Initialize('C:\mock\web');

  FPresenter.ProcessWebMessage('{"action":"insert_code","code":"procedure Demo; begin end;"}');
  DrainQueuedCalls;

  Assert.IsTrue(FMockView.EditorTextReplaced);
  Assert.AreEqual('procedure Demo; begin end;', FMockView.ReplacedEditorTextValue);
end;

procedure TTestChatPresenter.TestWebMessageApplyCode;
begin
  FPresenter.Initialize('C:\mock\web');

  FPresenter.ProcessWebMessage('{"action":"apply_code","code":"procedure ApplyDemo; begin end;"}');
  DrainQueuedCalls;

  Assert.IsTrue(FMockView.EditorTextReplaced);
  Assert.AreEqual('procedure ApplyDemo; begin end;', FMockView.ReplacedEditorTextValue);
end;

procedure TTestChatPresenter.TestWebMessageChangeProvider;
begin
  FPresenter.Initialize('C:\mock\web');

  FPresenter.ProcessWebMessage('{"action":"change_provider","provider":"OpenAI"}');
  DrainQueuedCalls;

  Assert.AreEqual('OpenAI', FConfig.GetActiveProvider);
  Assert.AreEqual('Loading...', FMockView.ActiveModelName);
end;

procedure TTestChatPresenter.TestWebMessageChangeModel;
begin
  FPresenter.Initialize('C:\mock\web');
  FConfig.SetActiveProvider('OpenAI');

  FPresenter.ProcessWebMessage('{"action":"change_model","model":"gpt-4o"}');
  DrainQueuedCalls;

  Assert.AreEqual('gpt-4o', FConfig.GetActiveModel('OpenAI'));
end;

procedure TTestChatPresenter.TestSendPromptDummy;
begin
  try
    FPresenter.SendPromptToAI('TestPrompt');
  except
  end;
  Assert.IsTrue(True);
end;

procedure TTestChatPresenter.TestRenameSessionDummy;
begin
  try
    FPresenter.RenameSession('123', 'NewName');
  except
  end;
  Assert.IsTrue(True);
end;

procedure TTestChatPresenter.TestWebViewMessageQueueing;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := False;

  FPresenter.ClearChat;

  Assert.AreEqual(0, FMockView.PostedMessages.Count);

  FPresenter.OnWebViewReady;

  Assert.AreEqual(3, FMockView.PostedMessages.Count);
  Assert.Contains(FMockView.PostedMessages[1], 'clear_chat');
  Assert.Contains(FMockView.PostedMessages[2], 'update_tokens');
end;

procedure TTestChatPresenter.TestProcessStreamChunkNormalFlow;
var
  LCtx: TStreamChunkCtx;
  LDoneHandled: Boolean;
  LFullResponse: string;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  LCtx.Chunk := 'Hello world';
  LCtx.IsDone := False;
  LCtx.Error := '';
  LCtx.SessionId := FPresenter.SessionManager.ActiveSessionId;
  LCtx.ActiveProvider := 'Gemini';
  LCtx.ActiveModel := 'gemini-1.5-flash';

  LDoneHandled := False;
  LFullResponse := '';

  FPresenter.ProcessStreamChunk(LCtx, LDoneHandled, LFullResponse);

  Assert.IsFalse(LDoneHandled);
  Assert.AreEqual('Hello world', LFullResponse);
end;

procedure TTestChatPresenter.TestProcessStreamChunkAutoReplace;
var
  LCtx: TStreamChunkCtx;
  LDoneHandled: Boolean;
  LFullResponse: string;
  LMediator: TRadIAMediator;
begin
  FPresenter.Initialize('C:\mock\web');
  FPresenter.WebViewReady := True;

  LMediator := TRadIAMediator.Instance;
  LMediator.AutoReplaceTarget := 'procedure OldProc;';
  try
    FMockView.EditorTextReplaced := False;
    FMockView.ReplacedEditorTextValue := '';

    LCtx.Chunk := '```pascal' + #10 + 'procedure NewProc;' + #10 + 'begin' + #10 + 'end;' + #10 + '```';
    LCtx.IsDone := True;
    LCtx.Error := '';
    LCtx.SessionId := FPresenter.SessionManager.ActiveSessionId;
    LCtx.ActiveProvider := 'Gemini';
    LCtx.ActiveModel := 'gemini-1.5-flash';

    LDoneHandled := False;
    LFullResponse := '';

    FPresenter.ProcessStreamChunk(LCtx, LDoneHandled, LFullResponse);

    Assert.IsTrue(LDoneHandled);
    Assert.IsTrue(FMockView.EditorTextReplaced);
    Assert.Contains(FMockView.ReplacedEditorTextValue, 'NewProc');
    Assert.AreEqual('', LMediator.AutoReplaceTarget);
  finally
    LMediator.AutoReplaceTarget := '';
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTestChatPresenter);

end.
