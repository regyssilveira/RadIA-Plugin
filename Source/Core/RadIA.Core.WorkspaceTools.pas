unit RadIA.Core.WorkspaceTools;

interface

uses
  RadIA.Core.Tools,
  RadIA.Core.Workspace;

procedure RegisterRadIAWorkspaceTools(
  const ARegistry: IRadIAToolRegistry;
  const AWorkspace: IRadIAWorkspaceFacade
);

implementation

uses
  System.JSON,
  System.IOUtils,
  System.Math,
  System.SysUtils,
  RadIA.Core.Patches;

type
  TRadIAWorkspaceToolKind = (
    wtkGetIDEState,
    wtkGetActiveProject,
    wtkGetActiveUnit,
    wtkListOpenFiles,
    wtkListProjectUnits,
    wtkGetEditorContent,
    wtkSaveActiveFile,
    wtkSaveTaskFiles,
    wtkGetEditorSelection,
    wtkGetCursorPosition,
    wtkGetCompilerMessages
  );

  TRadIAWorkspaceTool = class(TInterfacedObject, IRadIATool)
  private
    FKind: TRadIAWorkspaceToolKind;
    FWorkspace: IRadIAWorkspaceFacade;
    function BuildDescriptor(
      const AName: string;
      const ADescription: string;
      const AInputSchema: string;
      const ARisk: TRadIAToolRisk = trReadOnly
    ): TRadIAToolDescriptor;
    function ExecuteGetIDEState: TRadIAToolResult;
    function ExecuteGetActiveProject: TRadIAToolResult;
    function ExecuteGetActiveUnit: TRadIAToolResult;
    function ExecuteListOpenFiles: TRadIAToolResult;
    function ExecuteListProjectUnits: TRadIAToolResult;
    function ExecuteGetEditorContent(
      const ARequest: TRadIAToolRequest
    ): TRadIAToolResult;
    function ExecuteReadBuffers(const ARequest: TRadIAToolRequest): TRadIAToolResult;
    function ResolveReadTarget(const AFileName: string; const AProject: TRadIAProjectSnapshot;
      const AKnownFiles: TArray<string>): string;
    function EditorContentJson(const AContent: TRadIAEditorContent): TJSONObject;
    function ReadBufferTargets(const AArguments: string): TArray<string>;
    function ReadBuffersJson(const AReader: IRadIAEditorMutationFacade; const ATargets: TArray<string>;
      const AMaxCharacters, APerFile: Integer; out ATruncated: Boolean): TJSONObject;
    function ExecuteSaveActiveFile(const ARequest: TRadIAToolRequest): TRadIAToolResult;
    function ExecuteSaveTaskFiles(const ARequest: TRadIAToolRequest): TRadIAToolResult;
    function SaveTaskTarget(const AReader: IRadIAEditorMutationFacade;
      const APersistence: IRadIAEditorPersistenceFacade; const AFileName, ARevision: string): Boolean;
    procedure ValidateTaskSaveRevisions(const AInput: TJSONObject; const ATargets: TArray<string>;
      const AReader: IRadIAEditorMutationFacade);
    function ValidateSaveTarget(const AArguments: string;
      const AContent: TRadIAEditorContent; out AExpectedRevision: string): TRadIAToolResult;
    function ExecuteGetEditorSelection: TRadIAToolResult;
    function ExecuteGetCursorPosition: TRadIAToolResult;
    function ExecuteGetCompilerMessages(
      const ARequest: TRadIAToolRequest
    ): TRadIAToolResult;
    function GetIntegerArgument(
      const AArgumentsJson: string;
      const AName: string;
      const ADefault: Integer;
      const AMinimum: Integer;
      const AMaximum: Integer
    ): Integer;
    function StringArrayToJson(
      const AValues: TArray<string>
    ): string;
    function GetDescriptor: TRadIAToolDescriptor;
  public
    constructor Create(
      const AKind: TRadIAWorkspaceToolKind;
      const AWorkspace: IRadIAWorkspaceFacade
    );
    function Execute(
      const ARequest: TRadIAToolRequest
    ): TRadIAToolResult;
  end;

const
  CEmptyInputSchema =
    '{"type":"object","additionalProperties":false}';
  CObjectOutputSchema = '{"type":"object"}';
  CEditorInputSchema =
    '{"type":"object","properties":{"maxCharacters":{"type":"integer","minimum":1,' +
    '"maximum":1048576},"fileNames":{"type":"array","minItems":1,"maxItems":16,' +
    '"items":{"type":"string"}},"maxTotalCharacters":{"type":"integer","minimum":1,' +
    '"maximum":65536}},"additionalProperties":false}';
  CMessagesInputSchema =
    '{"type":"object","properties":{"maxCount":{"type":"integer","minimum":1,' +
    '"maximum":1000}},"additionalProperties":false}';
  CSaveInputSchema =
    '{"type":"object","properties":{"fileName":{"type":"string"},' +
    '"expectedRevision":{"type":"string"}},"additionalProperties":false}';

function SeverityToString(
  const ASeverity: TRadIACompilerMessageSeverity
): string;
begin
  case ASeverity of
    cmsInfo:
      Result := 'info';
    cmsWarning:
      Result := 'warning';
    cmsError:
      Result := 'error';
    cmsFatal:
      Result := 'fatal';
  else
    Result := 'info';
  end;
end;

procedure RegisterRadIAWorkspaceTools(
  const ARegistry: IRadIAToolRegistry;
  const AWorkspace: IRadIAWorkspaceFacade
);
var
  LKind: TRadIAWorkspaceToolKind;
begin
  if not Assigned(ARegistry) then
    raise EArgumentNilException.Create('ARegistry');
  if not Assigned(AWorkspace) then
    raise EArgumentNilException.Create('AWorkspace');

  for LKind := Low(TRadIAWorkspaceToolKind) to
    High(TRadIAWorkspaceToolKind) do
    ARegistry.RegisterTool(
      TRadIAWorkspaceTool.Create(LKind, AWorkspace)
    );
end;

{ TRadIAWorkspaceTool }

constructor TRadIAWorkspaceTool.Create(
  const AKind: TRadIAWorkspaceToolKind;
  const AWorkspace: IRadIAWorkspaceFacade
);
begin
  inherited Create;
  if not Assigned(AWorkspace) then
    raise EArgumentNilException.Create('AWorkspace');
  FKind := AKind;
  FWorkspace := AWorkspace;
end;

function TRadIAWorkspaceTool.BuildDescriptor(
  const AName: string;
  const ADescription: string;
  const AInputSchema: string;
  const ARisk: TRadIAToolRisk
): TRadIAToolDescriptor;
begin
  Result := TRadIAToolDescriptor.Create(
    AName,
    '1.0',
    ADescription,
    AInputSchema,
    CObjectOutputSchema,
    ARisk
  );
end;

function TRadIAWorkspaceTool.Execute(
  const ARequest: TRadIAToolRequest
): TRadIAToolResult;
begin
  case FKind of
    wtkGetIDEState:
      Result := ExecuteGetIDEState;
    wtkGetActiveProject:
      Result := ExecuteGetActiveProject;
    wtkGetActiveUnit:
      Result := ExecuteGetActiveUnit;
    wtkListOpenFiles:
      Result := ExecuteListOpenFiles;
    wtkListProjectUnits:
      Result := ExecuteListProjectUnits;
    wtkGetEditorContent:
      Result := ExecuteGetEditorContent(ARequest);
    wtkSaveActiveFile:
      Result := ExecuteSaveActiveFile(ARequest);
    wtkSaveTaskFiles:
      Result := ExecuteSaveTaskFiles(ARequest);
    wtkGetEditorSelection:
      Result := ExecuteGetEditorSelection;
    wtkGetCursorPosition:
      Result := ExecuteGetCursorPosition;
    wtkGetCompilerMessages:
      Result := ExecuteGetCompilerMessages(ARequest);
  else
    Result := TRadIAToolResult.Failed(
      'unsupported_tool',
      'Workspace tool kind is not supported.'
    );
  end;
end;

function TRadIAWorkspaceTool.ExecuteGetActiveProject:
  TRadIAToolResult;
var
  LJson: TJSONObject;
  LProject: TRadIAProjectSnapshot;
begin
  LProject := FWorkspace.GetActiveProject;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('name', LProject.Name);
    LJson.AddPair('fileName', LProject.FileName);
    LJson.AddPair('rootPath', LProject.RootPath);
    LJson.AddPair('configuration', LProject.Configuration);
    LJson.AddPair('platform', LProject.Platform);
    Result := TRadIAToolResult.Succeeded(LJson.ToJSON);
  finally
    LJson.Free;
  end;
end;

function TRadIAWorkspaceTool.ExecuteGetActiveUnit:
  TRadIAToolResult;
var
  LJson: TJSONObject;
begin
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('unitName', FWorkspace.GetActiveUnit);
    Result := TRadIAToolResult.Succeeded(LJson.ToJSON);
  finally
    LJson.Free;
  end;
end;

function TRadIAWorkspaceTool.ExecuteGetCompilerMessages(
  const ARequest: TRadIAToolRequest
): TRadIAToolResult;
var
  LArray: TJSONArray;
  LJson: TJSONObject;
  LMaxCount: Integer;
  LMessage: TRadIACompilerMessage;
  LMessages: TArray<TRadIACompilerMessage>;
  LRoot: TJSONObject;
begin
  LMaxCount := GetIntegerArgument(
    ARequest.ArgumentsJson,
    'maxCount',
    100,
    1,
    1000
  );
  LMessages := FWorkspace.GetCompilerMessages(LMaxCount);
  LRoot := TJSONObject.Create;
  try
    LArray := TJSONArray.Create;
    LRoot.AddPair('messages', LArray);
    for LMessage in LMessages do
    begin
      LJson := TJSONObject.Create;
      LJson.AddPair('severity', SeverityToString(LMessage.Severity));
      LJson.AddPair('text', LMessage.Text);
      LJson.AddPair('fileName', LMessage.FileName);
      LJson.AddPair('line', TJSONNumber.Create(LMessage.Line));
      LJson.AddPair('column', TJSONNumber.Create(LMessage.Column));
      LArray.AddElement(LJson);
    end;
    Result := TRadIAToolResult.Succeeded(LRoot.ToJSON);
  finally
    LRoot.Free;
  end;
end;

function TRadIAWorkspaceTool.ExecuteGetCursorPosition:
  TRadIAToolResult;
var
  LJson: TJSONObject;
  LPosition: TRadIAEditorPosition;
begin
  LPosition := FWorkspace.GetCursorPosition;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('line', TJSONNumber.Create(LPosition.Line));
    LJson.AddPair('column', TJSONNumber.Create(LPosition.Column));
    Result := TRadIAToolResult.Succeeded(LJson.ToJSON);
  finally
    LJson.Free;
  end;
end;

function TRadIAWorkspaceTool.ExecuteGetEditorContent(
  const ARequest: TRadIAToolRequest
): TRadIAToolResult;
var
  LContent: TRadIAEditorContent;
  LJson: TJSONObject;
  LMaxCharacters: Integer;
begin
  if Pos('"fileNames"', ARequest.ArgumentsJson) > 0 then
    Exit(ExecuteReadBuffers(ARequest));
  LMaxCharacters := GetIntegerArgument(
    ARequest.ArgumentsJson,
    'maxCharacters',
    32768,
    1,
    1048576
  );
  LContent := FWorkspace.GetEditorContent(LMaxCharacters);
  LJson := EditorContentJson(LContent);
  try
    Result := TRadIAToolResult.Succeeded(
      LJson.ToJSON,
      LContent.Truncated
    );
  finally
    LJson.Free;
  end;
end;

function TRadIAWorkspaceTool.EditorContentJson(const AContent: TRadIAEditorContent): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('unitName', AContent.UnitName);
  Result.AddPair('fileName', AContent.FileName);
  Result.AddPair('content', AContent.Content);
  Result.AddPair('revision', AContent.Revision);
  Result.AddPair('originalLength', TJSONNumber.Create(AContent.OriginalLength));
  Result.AddPair('truncated', TJSONBool.Create(AContent.Truncated));
end;

function TRadIAWorkspaceTool.ResolveReadTarget(const AFileName: string;
  const AProject: TRadIAProjectSnapshot; const AKnownFiles: TArray<string>): string;
var
  LRoot: string;
  LKnown: string;
  LKnownPath: string;
begin
  LRoot := AProject.RootPath;
  Result := AFileName;
  if not TPath.IsPathRooted(Result) then
    Result := TPath.Combine(LRoot, Result);
  Result := TPath.GetFullPath(Result);
  for LKnown in AKnownFiles do
  begin
    LKnownPath := LKnown;
    if not TPath.IsPathRooted(LKnownPath) then
      LKnownPath := TPath.Combine(LRoot, LKnownPath);
    if SameFileName(Result, TPath.GetFullPath(LKnownPath)) then
      Exit;
  end;
  if SameFileName(Result, AProject.FileName) then
    Exit;
  raise EArgumentException.Create('Read target is not an open file or active project unit.');
end;

function TRadIAWorkspaceTool.ReadBufferTargets(const AArguments: string): TArray<string>;
var
  LInput: TJSONObject;
  LNames: TJSONArray;
  LName: TJSONValue;
  LProject: TRadIAProjectSnapshot;
  LKnownFiles: TArray<string>;
begin
  Result := [];
  LProject := FWorkspace.GetActiveProject;
  LKnownFiles := FWorkspace.ListProjectUnits + FWorkspace.ListOpenFiles;
  LInput := TJSONObject.ParseJSONValue(AArguments) as TJSONObject;
  try
    LNames := LInput.GetValue('fileNames') as TJSONArray;
    if not Assigned(LNames) or (LNames.Count < 1) or (LNames.Count > 16) then
      raise EArgumentException.Create('fileNames must contain between 1 and 16 workspace filenames.');
    for LName in LNames do
    begin
      if not (LName is TJSONString) then
        raise EArgumentException.Create('Every filename must be a string.');
      Result := Result + [ResolveReadTarget(LName.Value, LProject, LKnownFiles)];
    end;
  finally
    LInput.Free;
  end;
end;

function TRadIAWorkspaceTool.ReadBuffersJson(const AReader: IRadIAEditorMutationFacade;
  const ATargets: TArray<string>; const AMaxCharacters, APerFile: Integer;
  out ATruncated: Boolean): TJSONObject;
var
  LFiles: TJSONArray;
  LRemaining: TJSONArray;
  LTarget: string;
  LBudget: Integer;
  LContent: TRadIAEditorContent;
begin
  Result := TJSONObject.Create;
  try
    LBudget := AMaxCharacters;
    LFiles := TJSONArray.Create;
    Result.AddPair('files', LFiles);
    LRemaining := TJSONArray.Create;
    Result.AddPair('remainingFileNames', LRemaining);
    ATruncated := False;
    for LTarget in ATargets do
      if LBudget <= 0 then
        LRemaining.Add(LTarget)
      else
      begin
        LContent := AReader.ReadContent(LTarget, Min(APerFile, LBudget));
        if LContent.FileName = '' then
          raise Exception.Create('A requested workspace file could not be read.');
        Dec(LBudget, Length(LContent.Content));
        ATruncated := ATruncated or LContent.Truncated;
        LFiles.AddElement(EditorContentJson(LContent));
      end;
    ATruncated := ATruncated or (LRemaining.Count > 0);
    Result.AddPair('truncated', TJSONBool.Create(ATruncated));
  except
    Result.Free;
    raise;
  end;
end;

function TRadIAWorkspaceTool.ExecuteReadBuffers(const ARequest: TRadIAToolRequest): TRadIAToolResult;
var
  LOutput: TJSONObject;
  LReader: IRadIAEditorMutationFacade;
  LBudget: Integer;
  LPerFile: Integer;
  LTruncated: Boolean;
begin
  if not Supports(FWorkspace, IRadIAEditorMutationFacade, LReader) then
    Exit(TRadIAToolResult.Failed('buffer_read_unavailable', 'This workspace cannot read named buffers.'));
  LBudget := GetIntegerArgument(ARequest.ArgumentsJson, 'maxTotalCharacters', 32768, 1, 65536);
  LPerFile := GetIntegerArgument(ARequest.ArgumentsJson, 'maxCharacters', 32768, 1, 1048576);
  LOutput := ReadBuffersJson(LReader, ReadBufferTargets(ARequest.ArgumentsJson), LBudget, LPerFile, LTruncated);
  try
    Result := TRadIAToolResult.Succeeded(LOutput.ToJSON, LTruncated);
  finally
    LOutput.Free;
  end;
end;

function TRadIAWorkspaceTool.ExecuteGetEditorSelection:
  TRadIAToolResult;
var
  LJson: TJSONObject;
  LSelection: TRadIAEditorSelection;
begin
  LSelection := FWorkspace.GetEditorSelection;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('content', LSelection.Content);
    LJson.AddPair('line', TJSONNumber.Create(LSelection.Line));
    LJson.AddPair('column', TJSONNumber.Create(LSelection.Column));
    Result := TRadIAToolResult.Succeeded(LJson.ToJSON);
  finally
    LJson.Free;
  end;
end;

function TRadIAWorkspaceTool.ValidateSaveTarget(const AArguments: string;
  const AContent: TRadIAEditorContent; out AExpectedRevision: string): TRadIAToolResult;
var
  LJson: TJSONObject;
  LFileName: string;
begin
  LJson := TJSONObject.ParseJSONValue(AArguments) as TJSONObject;
  try
    LFileName := LJson.GetValue<string>('fileName', '');
    AExpectedRevision := LJson.GetValue<string>('expectedRevision', '');
    if (LFileName <> '') and not SameFileName(LFileName, AContent.FileName) then
      Exit(TRadIAToolResult.Failed('active_file_changed',
        'The active file differs from the requested save target. Navigate to the task file first.'));
    if (AExpectedRevision <> '') and not SameText(AExpectedRevision, AContent.Revision) then
      Exit(TRadIAToolResult.Failed('precondition_failed',
        'The editor revision changed before saving. Read the current task buffer again.'));
    Result := TRadIAToolResult.Succeeded('{}');
  finally
    LJson.Free;
  end;
end;

function TRadIAWorkspaceTool.ExecuteSaveActiveFile(const ARequest: TRadIAToolRequest): TRadIAToolResult;
var
  LContent: TRadIAEditorContent;
  LJson: TJSONObject;
  LPersistence: IRadIAEditorPersistenceFacade;
  LRevisionPersistence: IRadIARevisionPersistenceFacade;
  LExpectedRevision: string;
  LSaved: Boolean;
begin
  if not Supports(FWorkspace, IRadIAEditorPersistenceFacade, LPersistence) then
    Exit(TRadIAToolResult.Failed(
      'editor_persistence_unavailable',
      'The active workspace cannot save editor files.'
    ));
  LContent := FWorkspace.GetEditorContent(1);
  if LContent.FileName = '' then
    Exit(TRadIAToolResult.Failed(
      'active_file_unavailable',
      'No active editor file is available to save.'
    ));
  Result := ValidateSaveTarget(ARequest.ArgumentsJson, LContent, LExpectedRevision);
  if not Result.Success then
    Exit;
  if (LExpectedRevision <> '') and Supports(FWorkspace, IRadIARevisionPersistenceFacade, LRevisionPersistence) then
    LSaved := LRevisionPersistence.SaveFileAtRevision(LContent.FileName, LExpectedRevision)
  else
    LSaved := LPersistence.SaveFile(LContent.FileName);
  if not LSaved then
    Exit(TRadIAToolResult.Failed(
      'editor_save_failed',
      'The Delphi IDE could not save the active editor file.'
    ));
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('fileName', LContent.FileName);
    LJson.AddPair('saved', TJSONBool.Create(True));
    LJson.AddPair('revision', LContent.Revision);
    Result := TRadIAToolResult.Succeeded(LJson.ToJSON);
  finally
    LJson.Free;
  end;
end;

procedure TRadIAWorkspaceTool.ValidateTaskSaveRevisions(const AInput: TJSONObject;
  const ATargets: TArray<string>; const AReader: IRadIAEditorMutationFacade);
var
  LRevisions: TJSONArray;
  LIndex: Integer;
  LContent: TRadIAEditorContent;
begin
  LRevisions := AInput.GetValue('expectedRevisions') as TJSONArray;
  if not Assigned(LRevisions) or (LRevisions.Count <> Length(ATargets)) then
    raise EArgumentException.Create('Every task file requires an expected revision.');
  for LIndex := 0 to High(ATargets) do
  begin
    if not (LRevisions[LIndex] is TJSONString) or (LRevisions[LIndex].Value = '') then
      raise EArgumentException.Create('Expected revisions must be non-empty strings.');
    LContent := AReader.ReadContent(ATargets[LIndex], 1);
    if LContent.Revision <> LRevisions[LIndex].Value then
      raise EArgumentException.Create('A task buffer revision changed before saving.');
  end;
end;

function TRadIAWorkspaceTool.SaveTaskTarget(const AReader: IRadIAEditorMutationFacade;
  const APersistence: IRadIAEditorPersistenceFacade; const AFileName, ARevision: string): Boolean;
var
  LRevisionPersistence: IRadIARevisionPersistenceFacade;
begin
  try
    if Supports(FWorkspace, IRadIARevisionPersistenceFacade, LRevisionPersistence) then
      Exit(LRevisionPersistence.SaveFileAtRevision(AFileName, ARevision));
    Result := AReader.ReadContent(AFileName, 1).Revision = ARevision;
    if Result then
      Result := APersistence.SaveFile(AFileName);
  except
    on E: Exception do
      Result := False;
  end;
end;

function TRadIAWorkspaceTool.ExecuteSaveTaskFiles(const ARequest: TRadIAToolRequest): TRadIAToolResult;
var
  LReader: IRadIAEditorMutationFacade;
  LPersistence: IRadIAEditorPersistenceFacade;
  LInput: TJSONObject;
  LOutput: TJSONObject;
  LItems: TJSONArray;
  LItem: TJSONObject;
  LTargets: TArray<string>;
  LTarget: string;
  LSaved: Boolean;
  LAllSaved: Boolean;
  LRevisions: TArray<string>;
  LRevision: TJSONValue;
  LIndex: Integer;
begin
  if not Supports(FWorkspace, IRadIAEditorMutationFacade, LReader) or
    not Supports(FWorkspace, IRadIAEditorPersistenceFacade, LPersistence) then
    Exit(TRadIAToolResult.Failed('editor_persistence_unavailable', 'Task buffer persistence is unavailable.'));
  LTargets := ReadBufferTargets(ARequest.ArgumentsJson);
  LInput := TJSONObject.ParseJSONValue(ARequest.ArgumentsJson) as TJSONObject;
  try
    ValidateTaskSaveRevisions(LInput, LTargets, LReader);
    LRevisions := [];
    for LRevision in LInput.GetValue('expectedRevisions') as TJSONArray do
      LRevisions := LRevisions + [LRevision.Value];
  finally
    LInput.Free;
  end;
  LOutput := TJSONObject.Create;
  try
    LItems := TJSONArray.Create;
    LOutput.AddPair('files', LItems);
    LAllSaved := True;
    LIndex := 0;
    for LTarget in LTargets do
    begin
      LSaved := SaveTaskTarget(LReader, LPersistence, LTarget, LRevisions[LIndex]);
      LAllSaved := LAllSaved and LSaved;
      LItem := TJSONObject.Create;
      LItems.AddElement(LItem);
      LItem.AddPair('fileName', LTarget);
      LItem.AddPair('saved', TJSONBool.Create(LSaved));
      LItem.AddPair('revision', LRevisions[LIndex]);
      Inc(LIndex);
    end;
    LOutput.AddPair('saved', TJSONBool.Create(LAllSaved));
    Result := TRadIAToolResult.Succeeded(LOutput.ToJSON);
  finally
    LOutput.Free;
  end;
end;

function TRadIAWorkspaceTool.ExecuteGetIDEState:
  TRadIAToolResult;
var
  LCapability: string;
  LCapabilities: TJSONArray;
  LJson: TJSONObject;
  LState: TRadIAIDEState;
begin
  LState := FWorkspace.GetIDEState;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('versionName', LState.VersionName);
    LJson.AddPair('platform', LState.Platform);
    LJson.AddPair(
      'shuttingDown',
      TJSONBool.Create(LState.ShuttingDown)
    );
    LCapabilities := TJSONArray.Create;
    LJson.AddPair('capabilities', LCapabilities);
    for LCapability in LState.Capabilities do
      LCapabilities.Add(LCapability);
    Result := TRadIAToolResult.Succeeded(LJson.ToJSON);
  finally
    LJson.Free;
  end;
end;

function TRadIAWorkspaceTool.ExecuteListOpenFiles:
  TRadIAToolResult;
begin
  Result := TRadIAToolResult.Succeeded(
    StringArrayToJson(FWorkspace.ListOpenFiles)
  );
end;

function TRadIAWorkspaceTool.ExecuteListProjectUnits:
  TRadIAToolResult;
begin
  Result := TRadIAToolResult.Succeeded(
    StringArrayToJson(FWorkspace.ListProjectUnits)
  );
end;

function TRadIAWorkspaceTool.GetDescriptor:
  TRadIAToolDescriptor;
begin
  case FKind of
    wtkGetIDEState:
      Result := BuildDescriptor(
        'GetIDEState',
        'Returns the active Delphi IDE version and capabilities.',
        CEmptyInputSchema
      );
    wtkGetActiveProject:
      Result := BuildDescriptor(
        'GetActiveProject',
        'Returns metadata for the active Delphi project.',
        CEmptyInputSchema
      );
    wtkGetActiveUnit:
      Result := BuildDescriptor(
        'GetActiveUnit',
        'Returns the active Delphi unit name.',
        CEmptyInputSchema
      );
    wtkListOpenFiles:
      Result := BuildDescriptor(
        'ListOpenFiles',
        'Lists files currently open in the Delphi IDE.',
        CEmptyInputSchema
      );
    wtkListProjectUnits:
      Result := BuildDescriptor(
        'ListProjectUnits',
        'Lists units owned by the active Delphi project.',
        CEmptyInputSchema
      );
    wtkGetEditorContent:
      Result := BuildDescriptor(
        'GetEditorContent',
        'Reads the active buffer, or up to 16 workspace fileNames with live revisions and a total character budget.',
        CEditorInputSchema
      );
    wtkSaveActiveFile:
      Result := BuildDescriptor(
        'SaveActiveFile',
        'Saves the active task buffer through the IDE; optional fileName and expectedRevision pin the target.',
        CSaveInputSchema,
        trReversibleWrite
      );
    wtkSaveTaskFiles:
      Result := BuildDescriptor(
        'SaveTaskFiles',
        'Saves up to 16 task buffers after checking every revision. Reports per-file and aggregate saved status.',
        '{"type":"object","properties":{' +
        '"fileNames":{"type":"array","minItems":1,"maxItems":16,"items":{"type":"string"}},' +
        '"expectedRevisions":{"type":"array","minItems":1,"maxItems":16,"items":{"type":"string"}}},' +
        '"required":["fileNames","expectedRevisions"],"additionalProperties":false}',
        trReversibleWrite
      );
    wtkGetEditorSelection:
      Result := BuildDescriptor(
        'GetEditorSelection',
        'Returns the active editor selection and cursor position.',
        CEmptyInputSchema
      );
    wtkGetCursorPosition:
      Result := BuildDescriptor(
        'GetCursorPosition',
        'Returns the active editor cursor position.',
        CEmptyInputSchema
      );
    wtkGetCompilerMessages:
      Result := BuildDescriptor(
        'GetCompilerMessages',
        'Returns structured compiler messages from the IDE.',
        CMessagesInputSchema
      );
  else
    Result := Default(TRadIAToolDescriptor);
  end;
end;

function TRadIAWorkspaceTool.GetIntegerArgument(
  const AArgumentsJson: string;
  const AName: string;
  const ADefault: Integer;
  const AMinimum: Integer;
  const AMaximum: Integer
): Integer;
var
  LJson: TJSONValue;
  LNumber: TJSONNumber;
  LObject: TJSONObject;
  LValue: TJSONValue;
begin
  Result := ADefault;
  LJson := TJSONObject.ParseJSONValue(AArgumentsJson);
  try
    if not (LJson is TJSONObject) then
      raise EArgumentException.Create(
        'Tool arguments must be a JSON object.'
      );
    LObject := TJSONObject(LJson);
    LValue := LObject.GetValue(AName);
    if not Assigned(LValue) then
      Exit;
    if not (LValue is TJSONNumber) then
      raise EArgumentException.CreateFmt(
        'Argument "%s" must be an integer.',
        [AName]
      );

    LNumber := TJSONNumber(LValue);
    Result := LNumber.AsInt;
    if (Result < AMinimum) or (Result > AMaximum) then
      raise EArgumentOutOfRangeException.CreateFmt(
        'Argument "%s" must be between %d and %d.',
        [AName, AMinimum, AMaximum]
      );
  finally
    LJson.Free;
  end;
end;

function TRadIAWorkspaceTool.StringArrayToJson(
  const AValues: TArray<string>
): string;
var
  LArray: TJSONArray;
  LRoot: TJSONObject;
  LValue: string;
begin
  LRoot := TJSONObject.Create;
  try
    LArray := TJSONArray.Create;
    LRoot.AddPair('items', LArray);
    for LValue in AValues do
      LArray.Add(LValue);
    Result := LRoot.ToJSON;
  finally
    LRoot.Free;
  end;
end;

end.
