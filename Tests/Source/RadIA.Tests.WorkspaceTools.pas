unit RadIA.Tests.WorkspaceTools;

interface

uses
  DUnitX.TestFramework,
  RadIA.Core.Patches,
  RadIA.Core.Tools,
  RadIA.Core.Workspace;

type
  TRadIAFakeWorkspaceFacade = class(
    TInterfacedObject,
    IRadIAWorkspaceFacade,
    IRadIAEditorMutationFacade,
    IRadIAEditorPersistenceFacade,
    IRadIARevisionPersistenceFacade
  )
  private
    FSaveCalls: Integer;
    FAtomicSaveCalls: Integer;
    FRejectAtomicSave: Boolean;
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
    function SaveFile(const AFileName: string): Boolean;
    function SaveFileAtRevision(const AFileName, AExpectedRevision: string): Boolean;
    function ReloadFile(const AFileName: string): Boolean;
    function ReadContent(const AFileName: string; const AMaxCharacters: Integer): TRadIAEditorContent;
    function ApplyContent(const AFileName, AExpectedRevision, ANewContent: string;
      out AAppliedRevision: string): Boolean;
    property SaveCalls: Integer read FSaveCalls;
    property AtomicSaveCalls: Integer read FAtomicSaveCalls;
    property RejectAtomicSave: Boolean read FRejectAtomicSave write FRejectAtomicSave;
  end;

  [TestFixture]
  TTestRadIAWorkspaceTools = class
  private
    FExecutor: IRadIAToolExecutor;
    FWorkspaceObject: TRadIAFakeWorkspaceFacade;
    FRegistry: IRadIAToolRegistry;
    function ExecuteTool(
      const AName: string;
      const AArgumentsJson: string
    ): TRadIAToolResult;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;

    [Test]
    procedure TestRegistersCompleteWorkspaceSlice;
    [Test]
    procedure TestGetIDEStateReturnsStructuredJson;
    [Test]
    procedure TestGetEditorContentReportsTruncation;
    [Test]
    procedure TestSaveActiveFileUsesPersistence;
    [Test]
    procedure TestBatchSaveReportsPartialFailure;
    [Test]
    procedure TestBatchSaveRejectsStaleRevisionBeforeAnyWrite;
    [Test]
    procedure TestSaveRejectsChangedFileOrRevision;
    [Test]
    procedure TestSaveDoesNotFallBackAfterAtomicRevisionFailure;
    [Test]
    procedure TestGroupedReadsPreserveScopeAndCharacterBudget;
    [Test]
    procedure TestGetCompilerMessagesReturnsStructuredMessages;
    [Test]
    procedure TestInvalidLimitReturnsExecutionError;
    [Test]
    procedure TestListOpenFilesReturnsItems;
  end;

implementation

uses
  System.JSON,
  System.SysUtils,
  RadIA.Core.ToolRegistry,
  RadIA.Core.WorkspaceTools;

{ TRadIAFakeWorkspaceFacade }

function TRadIAFakeWorkspaceFacade.GetActiveProject:
  TRadIAProjectSnapshot;
begin
  Result := TRadIAProjectSnapshot.Create(
    'SampleProject',
    'C:\Sample\SampleProject.dproj',
    'C:\Sample\',
    'Debug',
    'Win32'
  );
end;

function TRadIAFakeWorkspaceFacade.GetActiveUnit: string;
begin
  Result := 'Sample.Unit';
end;

function TRadIAFakeWorkspaceFacade.GetCompilerMessages(
  const AMaxCount: Integer
): TArray<TRadIACompilerMessage>;
begin
  if AMaxCount <= 0 then
    Exit(nil);
  Result := [
    TRadIACompilerMessage.Create(
      cmsError,
      'Undeclared identifier.',
      'Sample.Unit.pas',
      42,
      7
    )
  ];
end;

function TRadIAFakeWorkspaceFacade.GetCursorPosition:
  TRadIAEditorPosition;
begin
  Result := TRadIAEditorPosition.Create(42, 7);
end;

function TRadIAFakeWorkspaceFacade.ReadContent(const AFileName: string;
  const AMaxCharacters: Integer): TRadIAEditorContent;
var
  LContent: string;
begin
  LContent := 'live buffer';
  Result := TRadIAEditorContent.Create('Sample.Unit', AFileName,
    Copy(LContent, 1, AMaxCharacters), 'live-revision', Length(LContent), Length(LContent) > AMaxCharacters);
end;

function TRadIAFakeWorkspaceFacade.ApplyContent(const AFileName, AExpectedRevision, ANewContent: string;
  out AAppliedRevision: string): Boolean;
begin
  AAppliedRevision := '';
  Result := False; // This read-only test facade never applies mutations.
end;

function TRadIAFakeWorkspaceFacade.GetEditorContent(
  const AMaxCharacters: Integer
): TRadIAEditorContent;
const
  CContent = 'abcdef';
var
  LContent: string;
  LTruncated: Boolean;
begin
  LTruncated := Length(CContent) > AMaxCharacters;
  if LTruncated then
    LContent := Copy(CContent, Low(CContent), AMaxCharacters)
  else
    LContent := CContent;
  Result := TRadIAEditorContent.Create(
    'Sample.Unit',
    'C:\Sample\Sample.Unit.pas',
    LContent,
    'revision-1',
    Length(CContent),
    LTruncated
  );
end;

function TRadIAFakeWorkspaceFacade.GetEditorSelection:
  TRadIAEditorSelection;
begin
  Result := TRadIAEditorSelection.Create('selected', 42, 7);
end;

function TRadIAFakeWorkspaceFacade.GetIDEState: TRadIAIDEState;
begin
  Result := TRadIAIDEState.Create(
    'Delphi 12 Athens',
    'Win32',
    False,
    ['EditorRead', 'ProjectRead']
  );
end;

function TRadIAFakeWorkspaceFacade.ListOpenFiles: TArray<string>;
begin
  Result := [
    'C:\Sample\First.pas',
    'C:\Sample\Second.pas'
  ];
end;

function TRadIAFakeWorkspaceFacade.ListProjectUnits: TArray<string>;
begin
  Result := [
    'C:\Sample\Sample.Unit.pas'
  ];
end;

function TRadIAFakeWorkspaceFacade.ReloadFile(
  const AFileName: string
): Boolean;
begin
  Result := False;
end;

function TRadIAFakeWorkspaceFacade.SaveFile(
  const AFileName: string
): Boolean;
begin
  Inc(FSaveCalls);
  Result := SameText(AFileName, 'C:\Sample\Sample.Unit.pas') or
    SameText(AFileName, 'C:\Sample\First.pas');
end;

{ TTestRadIAWorkspaceTools }

function TRadIAFakeWorkspaceFacade.SaveFileAtRevision(const AFileName, AExpectedRevision: string): Boolean;
begin
  Inc(FAtomicSaveCalls);
  if FRejectAtomicSave then
    Exit(False);
  if SameText(AFileName, 'C:\Sample\Sample.Unit.pas') then
    Result := AExpectedRevision = 'revision-1'
  else
    Result := AExpectedRevision = 'live-revision';
  if Result then
    Result := SaveFile(AFileName);
end;

function TTestRadIAWorkspaceTools.ExecuteTool(
  const AName: string;
  const AArgumentsJson: string
): TRadIAToolResult;
var
  LRequest: TRadIAToolRequest;
begin
  LRequest := TRadIAToolRequest.Create(
    AName,
    AArgumentsJson,
    'workspace-test'
  );
  Result := FExecutor.Execute(LRequest);
end;

procedure TTestRadIAWorkspaceTools.Setup;
var
  LWorkspace: IRadIAWorkspaceFacade;
begin
  FRegistry := TRadIAToolRegistry.Create;
  FWorkspaceObject := TRadIAFakeWorkspaceFacade.Create;
  LWorkspace := FWorkspaceObject;
  RegisterRadIAWorkspaceTools(FRegistry, LWorkspace);
  FExecutor := TRadIAToolExecutor.Create(FRegistry);
end;

procedure TTestRadIAWorkspaceTools.TearDown;
begin
  FExecutor := nil;
  FRegistry := nil;
end;

procedure TTestRadIAWorkspaceTools.TestGetCompilerMessagesReturnsStructuredMessages;
var
  LResult: TRadIAToolResult;
begin
  LResult := ExecuteTool(
    'GetCompilerMessages',
    '{"maxCount":10}'
  );

  Assert.IsTrue(LResult.Success);
  Assert.Contains(LResult.ContentJson, '"severity":"error"');
  Assert.Contains(LResult.ContentJson, '"line":42');
  Assert.Contains(LResult.ContentJson, 'Undeclared identifier.');
end;

procedure TTestRadIAWorkspaceTools.TestGetEditorContentReportsTruncation;
var
  LResult: TRadIAToolResult;
begin
  LResult := ExecuteTool(
    'GetEditorContent',
    '{"maxCharacters":3}'
  );

  Assert.IsTrue(LResult.Success);
  Assert.IsTrue(LResult.Truncated);
  Assert.Contains(LResult.ContentJson, '"content":"abc"');
  Assert.Contains(LResult.ContentJson, '"originalLength":6');
  Assert.Contains(LResult.ContentJson, '"truncated":true');
end;

procedure TTestRadIAWorkspaceTools.TestGetIDEStateReturnsStructuredJson;
var
  LJson: TJSONValue;
  LResult: TRadIAToolResult;
begin
  LResult := ExecuteTool('GetIDEState', '{}');

  Assert.IsTrue(LResult.Success);
  LJson := TJSONObject.ParseJSONValue(LResult.ContentJson);
  try
    Assert.IsNotNull(LJson);
    Assert.AreEqual(
      'Delphi 12 Athens',
      LJson.GetValue<string>('versionName')
    );
    Assert.AreEqual('Win32', LJson.GetValue<string>('platform'));
  finally
    LJson.Free;
  end;
end;

procedure TTestRadIAWorkspaceTools.TestInvalidLimitReturnsExecutionError;
var
  LResult: TRadIAToolResult;
begin
  LResult := ExecuteTool(
    'GetEditorContent',
    '{"maxCharacters":0}'
  );

  Assert.IsFalse(LResult.Success);
  Assert.AreEqual('tool_execution_failed', LResult.ErrorCode);
end;

procedure TTestRadIAWorkspaceTools.TestListOpenFilesReturnsItems;
var
  LResult: TRadIAToolResult;
begin
  LResult := ExecuteTool('ListOpenFiles', '{}');

  Assert.IsTrue(LResult.Success);
  Assert.Contains(LResult.ContentJson, 'First.pas');
  Assert.Contains(LResult.ContentJson, 'Second.pas');
end;

procedure TTestRadIAWorkspaceTools.TestSaveActiveFileUsesPersistence;
var
  LResult: TRadIAToolResult;
begin
  LResult := ExecuteTool('SaveActiveFile', '{}');

  Assert.IsTrue(LResult.Success, LResult.ErrorMessage);
  Assert.Contains(LResult.ContentJson, '"saved":true');
  Assert.Contains(LResult.ContentJson, 'Sample.Unit.pas');
  Assert.AreEqual<Integer>(0, FWorkspaceObject.AtomicSaveCalls);
end;

procedure TTestRadIAWorkspaceTools.TestSaveDoesNotFallBackAfterAtomicRevisionFailure;
var
  LResult: TRadIAToolResult;
begin
  FWorkspaceObject.RejectAtomicSave := True;
  LResult := ExecuteTool('SaveActiveFile', '{"expectedRevision":"revision-1"}');
  Assert.IsFalse(LResult.Success);
  Assert.AreEqual('editor_save_failed', LResult.ErrorCode);
  Assert.AreEqual<Integer>(1, FWorkspaceObject.AtomicSaveCalls);
  Assert.AreEqual<Integer>(0, FWorkspaceObject.SaveCalls);
end;

procedure TTestRadIAWorkspaceTools.TestBatchSaveReportsPartialFailure;
var
  LResult: TRadIAToolResult;
begin
  LResult := ExecuteTool('SaveTaskFiles',
    '{"fileNames":["First.pas","Second.pas"],"expectedRevisions":["live-revision","live-revision"]}');
  Assert.IsTrue(LResult.Success, LResult.ErrorMessage);
  Assert.Contains(LResult.ContentJson, 'First.pas');
  Assert.Contains(LResult.ContentJson, 'Second.pas');
  Assert.Contains(LResult.ContentJson, '"saved":true');
  Assert.Contains(LResult.ContentJson, '"saved":false');
end;

procedure TTestRadIAWorkspaceTools.TestBatchSaveRejectsStaleRevisionBeforeAnyWrite;
var
  LResult: TRadIAToolResult;
begin
  LResult := ExecuteTool('SaveTaskFiles',
    '{"fileNames":["First.pas","Second.pas"],"expectedRevisions":["live-revision","stale"]}');
  Assert.IsFalse(LResult.Success);
  Assert.AreEqual<Integer>(0, FWorkspaceObject.SaveCalls);
end;

procedure TTestRadIAWorkspaceTools.TestSaveRejectsChangedFileOrRevision;
var
  LResult: TRadIAToolResult;
begin
  LResult := ExecuteTool('SaveActiveFile', '{"fileName":"C:\\Other.pas"}');
  Assert.IsFalse(LResult.Success);
  Assert.AreEqual('active_file_changed', LResult.ErrorCode);
  LResult := ExecuteTool('SaveActiveFile', '{"expectedRevision":"stale"}');
  Assert.IsFalse(LResult.Success);
  Assert.AreEqual('precondition_failed', LResult.ErrorCode);
  LResult := ExecuteTool('SaveActiveFile', '{"expectedRevision":"revision-1"}');
  Assert.IsTrue(LResult.Success, LResult.ErrorMessage);
  Assert.AreEqual<Integer>(1, FWorkspaceObject.AtomicSaveCalls);
end;

procedure TTestRadIAWorkspaceTools.TestGroupedReadsPreserveScopeAndCharacterBudget;
var
  LResult: TRadIAToolResult;
begin
  LResult := ExecuteTool('GetEditorContent', '{"fileNames":["First.pas","Second.pas"]}');
  Assert.IsTrue(LResult.Success, LResult.ErrorMessage);
  Assert.Contains(LResult.ContentJson, 'live buffer');
  Assert.Contains(LResult.ContentJson, 'live-revision');
  Assert.Contains(LResult.ContentJson, 'Second.pas');
  LResult := ExecuteTool('GetEditorContent',
    '{"fileNames":["First.pas","Second.pas"],"maxTotalCharacters":3}');
  Assert.IsTrue(LResult.Success, LResult.ErrorMessage);
  Assert.IsTrue(LResult.Truncated);
  Assert.Contains(LResult.ContentJson, '"content":"liv"');
  Assert.Contains(LResult.ContentJson, 'remainingFileNames');
  LResult := ExecuteTool('GetEditorContent', '{"fileNames":["C:\\Outside.pas"]}');
  Assert.IsFalse(LResult.Success);
end;

procedure TTestRadIAWorkspaceTools.TestRegistersCompleteWorkspaceSlice;
var
  LTool: IRadIATool;
begin
  Assert.AreEqual(11, FRegistry.Count);
  Assert.IsTrue(FRegistry.TryResolve('SaveTaskFiles', LTool));
  Assert.IsTrue(FRegistry.TryResolve('GetIDEState', LTool));
  Assert.IsTrue(FRegistry.TryResolve('GetActiveProject', LTool));
  Assert.IsTrue(FRegistry.TryResolve('GetActiveUnit', LTool));
  Assert.IsTrue(FRegistry.TryResolve('ListOpenFiles', LTool));
  Assert.IsTrue(FRegistry.TryResolve('ListProjectUnits', LTool));
  Assert.IsTrue(FRegistry.TryResolve('GetEditorContent', LTool));
  Assert.IsTrue(FRegistry.TryResolve('SaveActiveFile', LTool));
  Assert.AreEqual(trReversibleWrite, LTool.Descriptor.Risk);
  Assert.IsTrue(FRegistry.TryResolve('GetEditorSelection', LTool));
  Assert.IsTrue(FRegistry.TryResolve('GetCursorPosition', LTool));
  Assert.IsTrue(FRegistry.TryResolve('GetCompilerMessages', LTool));
end;

initialization
  TDUnitX.RegisterTestFixture(TTestRadIAWorkspaceTools);

end.
