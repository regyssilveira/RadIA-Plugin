unit RadIA.UI.TerminalFrame;

interface

uses
  System.Classes,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  RadIA.Core.CliProcess,
  RadIA.Core.IDENavigation,
  RadIA.Core.Interfaces,
  RadIA.Core.JourneyContext,
  RadIA.Core.Terminal,
  RadIA.Core.TerminalDiagnostics,
  RadIA.Core.TerminalEmulator,
  RadIA.Core.ToolSecurity;

type
  TRadIATerminalHyperlink = record
    StartIndex: Integer;
    TextLength: Integer;
    Uri: string;
  end;

  IRadIATerminalLifecycleGuard = interface
    ['{81E20293-FA87-486D-BD47-75E0589DDDBC}']
    function IsAlive: Boolean;
    procedure Invalidate;
  end;

  TRadIATerminalFrame = class(TFrame)
  private
    FTopPanel: TPanel;
    FProfileLabel: TLabel;
    FProfileCombo: TComboBox;
    FSnippetLabel: TLabel;
    FSnippetCombo: TComboBox;
    FHistoryLabel: TLabel;
    FHistoryCombo: TComboBox;
    FCommandLabel: TLabel;
    FCommandEdit: TEdit;
    FDirectInputButton: TButton;
    FDirectInput: Boolean;
    FDirectInputUsed: Boolean;
    FDroppedItemCount: Integer;
    FTemporaryImageCount: Integer;
    FPaletteLabel: TLabel;
    FPaletteEdit: TEdit;
    FPaletteCombo: TComboBox;
    FPaletteItems: TArray<TRadIATerminalPaletteItem>;
    FRunButton: TButton;
    FStopButton: TButton;
    FClearButton: TButton;
    FOpenDiagnosticButton: TButton;
    FSendDiagnosticButton: TButton;
    FOutputEditor: TRichEdit;
    FOutputLabel: TLabel;
    FStatusLabel: TLabel;
    FJourneyLabel: TLabel;
    FScreen: IRadIATerminalEmulator;
    FHistory: TRadIATerminalHistory;
    FHistorySearchIndex: Integer;
    FHistorySearchQuery: string;
    FUpdatingHistorySearch: Boolean;
    FFocusQueued: Boolean;
    FSession: IRadIACliProcessSession;
    FAuthorizationPolicy: IRadIAToolAuthorizationPolicy;
    FNavigation: IRadIAIDENavigationFacade;
    FMediator: IRadIAMediator;
    FRedactor: IRadIASecretRedactor;
    FJourneyContext: IRadIAJourneyContextCoordinator;
    FLifecycleGuard: IInterface;
    FHyperlinks: TArray<TRadIATerminalHyperlink>;
    FTemporaryFiles: TStringList;
    procedure ApplyDeferredFocus(
      const AGuard: IRadIATerminalLifecycleGuard
    );
    procedure AppendOutput(const AText: string);
    procedure AppendSegment(
      const ASegment: TRadIATerminalTextSegment
    );
    procedure BuildControls;
    procedure BuildCommandControls;
    procedure BuildDiagnosticControls;
    procedure BuildPaletteControls;
    procedure ConfigureControlHints;
    function CanRunCommand(
      const AProfile: TRadIATerminalProfile;
      const ACommand: string;
      const AWorkingDirectory: string
    ): Boolean;
    function CanOpenLink(const AUri: string): Boolean;
    procedure ClearClick(Sender: TObject);
    procedure CommandChange(Sender: TObject);
    procedure CommandExit(Sender: TObject);
    procedure CommandKeyDown(
      Sender: TObject;
      var Key: Word;
      Shift: TShiftState
    );
    procedure CommandKeyPress(Sender: TObject; var Key: Char);
    procedure DirectInputClick(Sender: TObject);
    procedure FinishCommand(
      const ACommand: string;
      const AProfileId: string;
      const AResult: TRadIACliProcessResult
    );
    procedure FilesDropped(
      Sender: TObject;
      const AFiles: TArray<string>
    );
    function GetWorkingDirectory: string;
    procedure GetTerminalSize(
      out AColumns: SmallInt;
      out ARows: SmallInt
    );
    procedure HandleRunningInput;
    procedure HistoryChange(Sender: TObject);
    procedure LoadHistory;
    procedure LogTerminalSession;
    procedure PaletteChange(Sender: TObject);
    procedure PaletteKeyDown(
      Sender: TObject;
      var Key: Word;
      Shift: TShiftState
    );
    procedure PaletteQueryChange(Sender: TObject);
    procedure OutputMouseDown(
      Sender: TObject;
      Button: TMouseButton;
      Shift: TShiftState;
      X: Integer;
      Y: Integer
    );
    procedure OutputDoubleClick(Sender: TObject);
    procedure OutputKeyDown(
      Sender: TObject;
      var Key: Word;
      Shift: TShiftState
    );
    procedure OutputKeyPress(Sender: TObject; var Key: Char);
    procedure OpenDiagnosticClick(Sender: TObject);
    procedure OutputMouseUp(
      Sender: TObject;
      Button: TMouseButton;
      Shift: TShiftState;
      X: Integer;
      Y: Integer
    );
    procedure SendMouseInput(
      const AButton: TMouseButton;
      const AHorizontalPosition: Integer;
      const AVerticalPosition: Integer;
      const APressed: Boolean
    );
    procedure SendDiagnosticClick(Sender: TObject);
    procedure SetDirectInput(const AEnabled: Boolean);
    function TryHandleClipboardPaste: Boolean;
    function TrySaveClipboardImage(out AFileName: string): Boolean;
    procedure UsePaths(const APaths: TArray<string>);
    function SafeCaretPosition(
      const ALinePosition: NativeInt;
      const AColumn: Integer
    ): Integer;
    procedure QueueCompletion(
      const AGuard: IRadIATerminalLifecycleGuard;
      const ACommand: string;
      const AProfileId: string;
      const AResult: TRadIACliProcessResult
    );
    procedure QueueOutput(
      const AGuard: IRadIATerminalLifecycleGuard;
      const AChunk: string
    );
    procedure RenderOutput;
    procedure RefreshPalette;
    procedure RefreshJourneyContext;
    procedure RunClick(Sender: TObject);
    procedure SnippetChange(Sender: TObject);
    procedure StopClick(Sender: TObject);
    function TryGetSelectedDiagnostic(
      out ADiagnostic: TRadIATerminalDiagnostic
    ): Boolean;
  protected
    procedure CreateWnd; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ApplyCurrentTheme;
    procedure SetTheme(const AThemeName: string);
    procedure EnsureVisibleContent;
    {$IFDEF TESTS}
    function TestJourneyCaption: string;
    procedure TestAppendOutput(const AText: string);
    {$ENDIF}
  end;

  TRadIATerminalTabsFrame = class(TCustomFrame)
  private
    FAddButton: TButton;
    FCloseButton: TButton;
    FNextSessionNumber: Integer;
    FPageControl: TPageControl;
    FToolbar: TPanel;
    procedure AddClick(Sender: TObject);
    function AddSession: TRadIATerminalFrame;
    procedure CloseClick(Sender: TObject);
    function GetActiveSession: TRadIATerminalFrame;
    function HasAccessibleLabels(
      const ASession: TRadIATerminalFrame
    ): Boolean;
    function HasCommandInput(
      const ASession: TRadIATerminalFrame
    ): Boolean;
    function HasOutput(
      const ASession: TRadIATerminalFrame
    ): Boolean;
    function HasRequiredControls(
      const ASession: TRadIATerminalFrame
    ): Boolean;
    function IsAvailableTabStop(const AControl: TWinControl): Boolean;
    function CountTabStops(
      const ASession: TRadIATerminalFrame
    ): Integer;
    procedure WriteSmokeEvidence(
      const ASession: TRadIATerminalFrame
    );
  protected
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ApplyCurrentTheme;
    procedure EnsureVisibleContent;
    {$IFDEF TESTS}
    procedure TestAddSession;
    function TestActiveSession: TObject;
    procedure TestCloseSession;
    function TestSessionCount: Integer;
    function TestAccessibilityReady: Boolean;
    {$ENDIF}
  end;

implementation

{$R *.dfm}
{$R RadIA.UI.TerminalTabsFrame.dfm}

uses
  System.DateUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.SyncObjs,
  System.SysUtils,
  Winapi.Messages,
  Winapi.RichEdit,
  Winapi.ShellAPI,
  Winapi.Windows,
  Vcl.Clipbrd,
  Vcl.Dialogs,
  Vcl.Graphics,
  Vcl.Imaging.pngimage,
  RadIA.Core.AgentExecutors,
  RadIA.Core.CliMcpSettings,
  RadIA.Core.Container,
  RadIA.Core.Mediator,
  RadIA.Core.Logger,
  RadIA.Core.PseudoTerminal,
  RadIA.Core.Tools,
  RadIA.OTA.Helper,
  RadIA.UI.Resources,
  ToolsAPI;

type
  TRadIATerminalFilesDroppedEvent = procedure(
    Sender: TObject;
    const AFiles: TArray<string>
  ) of object;

  TRadIATerminalDropEdit = class(TRichEdit)
  private
    FOnFilesDropped: TRadIATerminalFilesDroppedEvent;
    procedure WMDropFiles(var AMessage: TWMDropFiles); message WM_DROPFILES;
  protected
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
  public
    property OnFilesDropped: TRadIATerminalFilesDroppedEvent
      read FOnFilesDropped write FOnFilesDropped;
  end;

  TRadIATerminalLifecycleGuard = class(
    TInterfacedObject,
    IRadIATerminalLifecycleGuard
  )
  private
    FAlive: Integer;
  public
    constructor Create;
    function IsAlive: Boolean;
    procedure Invalidate;
  end;

function ReadRadIADroppedFiles(const ADrop: HDROP): TArray<string>;
var
  LBuffer: TArray<Char>;
  LCount: Integer;
  LIndex: Integer;
  LLength: Cardinal;
begin
  LCount := DragQueryFile(ADrop, $FFFFFFFF, nil, 0);
  SetLength(Result, LCount);
  for LIndex := 0 to LCount - 1 do
  begin
    LLength := DragQueryFile(ADrop, LIndex, nil, 0);
    SetLength(LBuffer, LLength + 1);
    DragQueryFile(ADrop, LIndex, PChar(LBuffer), Length(LBuffer));
    Result[LIndex] := PChar(LBuffer);
  end;
end;

{ TRadIATerminalDropEdit }

procedure TRadIATerminalDropEdit.CreateWnd;
begin
  inherited CreateWnd;
  DragAcceptFiles(Handle, True);
end;

procedure TRadIATerminalDropEdit.DestroyWnd;
begin
  DragAcceptFiles(Handle, False);
  inherited DestroyWnd;
end;

procedure TRadIATerminalDropEdit.WMDropFiles(var AMessage: TWMDropFiles);
var
  LFiles: TArray<string>;
begin
  try
    LFiles := ReadRadIADroppedFiles(AMessage.Drop);
    if Assigned(FOnFilesDropped) and (Length(LFiles) > 0) then
      FOnFilesDropped(Self, LFiles);
  finally
    DragFinish(AMessage.Drop);
  end;
end;

{ TRadIATerminalLifecycleGuard }

constructor TRadIATerminalLifecycleGuard.Create;
begin
  inherited Create;
  FAlive := 1;
end;

procedure TRadIATerminalLifecycleGuard.Invalidate;
begin
  TInterlocked.Exchange(FAlive, 0);
end;

function TRadIATerminalLifecycleGuard.IsAlive: Boolean;
begin
  Result := TInterlocked.CompareExchange(FAlive, 0, 0) <> 0;
end;

{ TRadIATerminalFrame }

constructor TRadIATerminalFrame.Create(AOwner: TComponent);
var
  LAppData: string;
begin
  inherited Create(AOwner);
  FTemporaryFiles := TStringList.Create;
  Align := alClient;
  FLifecycleGuard := TRadIATerminalLifecycleGuard.Create;
  FScreen := TRadIATerminalEmulatorFactory.CreateNative;

  LAppData := GetEnvironmentVariable('APPDATA');
  if LAppData = '' then
    LAppData := TPath.GetHomePath;
  FHistory := TRadIATerminalHistory.Create(
    TPath.Combine(LAppData, 'RadIA\terminal-history.json')
  );
  FHistorySearchIndex := -1;
  TRadIAContainer.TryResolve<IRadIAToolAuthorizationPolicy>(
    FAuthorizationPolicy
  );
  TRadIAContainer.TryResolve<IRadIAJourneyContextCoordinator>(
    FJourneyContext
  );
  TRadIAContainer.TryResolve<IRadIAIDENavigationFacade>(FNavigation);
  if not TRadIAContainer.TryResolve<IRadIAMediator>(FMediator) then
    FMediator := TRadIAMediator.Instance;
  FRedactor := TRadIASecretRedactor.Create;
end;

destructor TRadIATerminalFrame.Destroy;
var
  LFileName: string;
  LGuard: IRadIATerminalLifecycleGuard;
begin
  if Supports(
    FLifecycleGuard,
    IRadIATerminalLifecycleGuard,
    LGuard
  ) then
    LGuard.Invalidate;
  if Assigned(FSession) then
  begin
    FSession.Cancel;
    FSession := nil;
  end;
  FScreen := nil;
  FRedactor := nil;
  FMediator := nil;
  FNavigation := nil;
  FHistory.Free;
  for LFileName in FTemporaryFiles do
    try
      if TFile.Exists(LFileName) then
        TFile.Delete(LFileName);
    except
      OutputDebugString(PChar('RadIA terminal temporary file cleanup failed.'));
    end;
  FTemporaryFiles.Free;
  inherited Destroy;
end;

procedure TRadIATerminalFrame.CreateWnd;
begin
  inherited;
  if Assigned(FTopPanel) then
    Exit;
  BuildControls;
  ApplyCurrentTheme;
end;

procedure TRadIATerminalFrame.BuildControls;
var
  LProfile: TRadIATerminalProfile;
  LSnippet: TRadIATerminalSnippet;
begin
  FTopPanel := TPanel.Create(Self);
  FTopPanel.Parent := Self;
  FTopPanel.Align := alTop;
  FTopPanel.Height := 220;
  FTopPanel.BevelOuter := bvNone;
  FTopPanel.ShowCaption := False;

  FProfileLabel := TLabel.Create(Self);
  FProfileLabel.Parent := FTopPanel;
  FProfileLabel.SetBounds(8, 6, 180, 17);
  FProfileLabel.Caption := 'Shell profile';

  FProfileCombo := TComboBox.Create(Self);
  FProfileCombo.Parent := FTopPanel;
  FProfileCombo.SetBounds(8, 24, 180, 25);
  FProfileCombo.Style := csDropDownList;
  FProfileLabel.FocusControl := FProfileCombo;
  for LProfile in TRadIATerminalCatalog.Profiles do
    FProfileCombo.Items.Add(LProfile.DisplayName);
  FProfileCombo.ItemIndex := 0;

  FSnippetLabel := TLabel.Create(Self);
  FSnippetLabel.Parent := FTopPanel;
  FSnippetLabel.SetBounds(196, 6, 180, 17);
  FSnippetLabel.Caption := 'Command snippet';

  FSnippetCombo := TComboBox.Create(Self);
  FSnippetCombo.Parent := FTopPanel;
  FSnippetCombo.SetBounds(196, 24, 180, 25);
  FSnippetCombo.Style := csDropDownList;
  FSnippetLabel.FocusControl := FSnippetCombo;
  FSnippetCombo.Items.Add('Snippets...');
  for LSnippet in TRadIATerminalCatalog.Snippets do
    FSnippetCombo.Items.Add(LSnippet.Name);
  FSnippetCombo.ItemIndex := 0;
  FSnippetCombo.OnChange := SnippetChange;

  FHistoryLabel := TLabel.Create(Self);
  FHistoryLabel.Parent := FTopPanel;
  FHistoryLabel.SetBounds(384, 6, 220, 17);
  FHistoryLabel.Caption := 'Command history';

  FHistoryCombo := TComboBox.Create(Self);
  FHistoryCombo.Parent := FTopPanel;
  FHistoryCombo.SetBounds(384, 24, 220, 25);
  FHistoryCombo.Style := csDropDownList;
  FHistoryLabel.FocusControl := FHistoryCombo;
  FHistoryCombo.OnChange := HistoryChange;

  BuildCommandControls;

  BuildDiagnosticControls;

  BuildPaletteControls;
  ConfigureControlHints;

  FJourneyLabel := TLabel.Create(Self);
  FJourneyLabel.Parent := FTopPanel;
  FJourneyLabel.SetBounds(8, 153, 820, 17);
  FJourneyLabel.Caption := 'Journey: Detached';
  FJourneyLabel.Hint :=
    'Shared context identity used by chat, terminal, and editor for the active project.';
  FJourneyLabel.ShowHint := True;

  FStatusLabel := TLabel.Create(Self);
  FStatusLabel.Parent := FTopPanel;
  FStatusLabel.SetBounds(8, 175, 596, 17);
  FStatusLabel.Caption := 'Ready';

  FOutputLabel := TLabel.Create(Self);
  FOutputLabel.Parent := FTopPanel;
  FOutputLabel.SetBounds(8, 197, 820, 17);
  FOutputLabel.Caption := 'Terminal output';

  FOutputEditor := TRadIATerminalDropEdit.Create(Self);
  FOutputEditor.Parent := Self;
  FOutputEditor.Align := alClient;
  FOutputEditor.ReadOnly := True;
  FOutputEditor.WantReturns := True;
  FOutputEditor.WantTabs := True;
  FOutputEditor.ScrollBars := ssBoth;
  FOutputEditor.WordWrap := False;
  FOutputEditor.Font.Name := 'Consolas';
  FOutputEditor.Font.Size := 10;
  FOutputEditor.OnDblClick := OutputDoubleClick;
  FOutputEditor.OnKeyDown := OutputKeyDown;
  FOutputEditor.OnKeyPress := OutputKeyPress;
  FOutputEditor.OnMouseDown := OutputMouseDown;
  FOutputEditor.OnMouseUp := OutputMouseUp;
  TRadIATerminalDropEdit(FOutputEditor).OnFilesDropped := FilesDropped;
  FOutputLabel.FocusControl := FOutputEditor;
  FOutputEditor.Hint := 'Terminal output follows the IDE theme; explicit ANSI colors are preserved';
  FOutputEditor.ShowHint := True;
  LoadHistory;
  RefreshJourneyContext;
end;

procedure TRadIATerminalFrame.BuildCommandControls;
begin
  FCommandLabel := TLabel.Create(Self);
  FCommandLabel.Parent := FTopPanel;
  FCommandLabel.SetBounds(8, 55, 596, 17);
  FCommandLabel.Caption := 'Terminal command';

  FCommandEdit := TEdit.Create(Self);
  FCommandEdit.Parent := FTopPanel;
  FCommandEdit.SetBounds(8, 73, 492, 25);
  FCommandLabel.FocusControl := FCommandEdit;
  FCommandEdit.OnChange := CommandChange;
  FCommandEdit.OnExit := CommandExit;
  FCommandEdit.OnKeyDown := CommandKeyDown;
  FCommandEdit.OnKeyPress := CommandKeyPress;

  FDirectInputButton := TButton.Create(Self);
  FDirectInputButton.Parent := FTopPanel;
  FDirectInputButton.SetBounds(508, 71, 96, 27);
  FDirectInputButton.Caption := 'Direct input';
  FDirectInputButton.Enabled := False;
  FDirectInputButton.OnClick := DirectInputClick;

  FRunButton := TButton.Create(Self);
  FRunButton.Parent := FTopPanel;
  FRunButton.SetBounds(612, 71, 72, 27);
  FRunButton.Caption := 'Run';
  FRunButton.Default := True;
  FRunButton.OnClick := RunClick;

  FStopButton := TButton.Create(Self);
  FStopButton.Parent := FTopPanel;
  FStopButton.SetBounds(692, 71, 72, 27);
  FStopButton.Caption := 'Stop';
  FStopButton.Enabled := False;
  FStopButton.OnClick := StopClick;

  FClearButton := TButton.Create(Self);
  FClearButton.Parent := FTopPanel;
  FClearButton.SetBounds(772, 71, 72, 27);
  FClearButton.Caption := 'Clear';
  FClearButton.OnClick := ClearClick;
end;

procedure TRadIATerminalFrame.BuildPaletteControls;
begin
  FPaletteLabel := TLabel.Create(Self);
  FPaletteLabel.Parent := FTopPanel;
  FPaletteLabel.SetBounds(8, 104, 280, 17);
  FPaletteLabel.Caption := 'Command palette (Ctrl+P)';

  FPaletteEdit := TEdit.Create(Self);
  FPaletteEdit.Parent := FTopPanel;
  FPaletteEdit.SetBounds(8, 122, 280, 25);
  FPaletteEdit.TextHint := 'Search snippets and history';
  FPaletteEdit.OnChange := PaletteQueryChange;
  FPaletteEdit.OnKeyDown := PaletteKeyDown;
  FPaletteLabel.FocusControl := FPaletteEdit;

  FPaletteCombo := TComboBox.Create(Self);
  FPaletteCombo.Parent := FTopPanel;
  FPaletteCombo.SetBounds(296, 122, 548, 25);
  FPaletteCombo.Style := csDropDownList;
  FPaletteCombo.OnChange := PaletteChange;
end;

procedure TRadIATerminalFrame.ConfigureControlHints;
begin
  FProfileCombo.Hint := 'Select the shell executable and argument profile for this terminal session';
  FSnippetCombo.Hint := 'Insert a safe predefined command into the command field without running it';
  FHistoryCombo.Hint := 'Restore a command from local terminal history without executing it';
  FCommandEdit.Hint := 'Enter runs or sends input. Ctrl+R searches history and Ctrl+P opens the palette';
  FDirectInputButton.Hint :=
    'Send keys immediately to the active interactive terminal';
  FRunButton.Hint := 'Run the command after execution policy and consent checks';
  FStopButton.Hint := 'Cancel the active process and its child process tree';
  FClearButton.Hint := 'Clear visible terminal output without deleting command history';
  FOpenDiagnosticButton.Hint :=
    'Open the Delphi source position recognized on the selected terminal line';
  FSendDiagnosticButton.Hint :=
    'Send only the recognized and sanitized Delphi diagnostic to chat';
  FPaletteEdit.Hint := 'Filter command snippets and local history. Press Enter to select a result';
  FPaletteCombo.Hint := 'Choose a filtered command and place it in the command field';

  FProfileCombo.ShowHint := True;
  FSnippetCombo.ShowHint := True;
  FHistoryCombo.ShowHint := True;
  FCommandEdit.ShowHint := True;
  FDirectInputButton.ShowHint := True;
  FRunButton.ShowHint := True;
  FStopButton.ShowHint := True;
  FClearButton.ShowHint := True;
  FOpenDiagnosticButton.ShowHint := True;
  FSendDiagnosticButton.ShowHint := True;
  FPaletteEdit.ShowHint := True;
  FPaletteCombo.ShowHint := True;
end;

procedure TRadIATerminalFrame.AppendOutput(const AText: string);
begin
  if AText = '' then
    Exit;
  FScreen.Feed(AText);
  RenderOutput;
end;

procedure TRadIATerminalFrame.RenderOutput;
var
  LCaretPosition: NativeInt;
  LSafeCaretPosition: Integer;
  LSegment: TRadIATerminalTextSegment;
begin
  FHyperlinks := nil;
  SendMessage(FOutputEditor.Handle, WM_SETREDRAW, 0, 0);
  try
    FOutputEditor.Clear;
    for LSegment in FScreen.RenderSegments do
      AppendSegment(LSegment);
    if Assigned(FSession) and FSession.IsRunning and
      FSession.IsPseudoTerminal then
    begin
      LCaretPosition := SendMessage(
        FOutputEditor.Handle,
        EM_LINEINDEX,
        FScreen.CursorRow,
        0
      );
      LSafeCaretPosition := SafeCaretPosition(
        LCaretPosition,
        FScreen.CursorColumn
      );
      if LSafeCaretPosition >= 0 then
        FOutputEditor.SelStart := Min(
          Length(FOutputEditor.Text),
          LSafeCaretPosition
        );
    end;
  finally
    SendMessage(FOutputEditor.Handle, WM_SETREDRAW, 1, 0);
    FOutputEditor.Invalidate;
  end;
end;

procedure TRadIATerminalFrame.AppendSegment(
  const ASegment: TRadIATerminalTextSegment
);
const
  TERMINAL_COLORS: array[TRadIATerminalColor] of TColor = (
    clWindowText,
    clBlack,
    $000000CC,
    $0000A000,
    $0000A0A0,
    $00CC0000,
    $00A000A0,
    $00A0A000,
    $00C0C0C0,
    $00606060,
    $004040FF,
    $0040E040,
    $0040E0E0,
    $00FF8080,
    $00E040E0,
    $00E0E040,
    clWhite
  );
var
  LBackground: TColor;
  LCharacterFormat: TCharFormat2;
  LForeground: TColor;
  LSwapColor: TColor;
  LHyperlink: TRadIATerminalHyperlink;
  function RgbColor(const ARgb: Integer): TColor;
  begin
    Result := RGB(
      (ARgb shr 16) and $FF,
      (ARgb shr 8) and $FF,
      ARgb and $FF
    );
  end;
begin
  FOutputEditor.SelStart := Length(FOutputEditor.Text);
  FOutputEditor.SelLength := 0;
  if ASegment.Style.ForegroundRgb >= 0 then
    LForeground := RgbColor(ASegment.Style.ForegroundRgb)
  else if ASegment.Style.Foreground = tcDefault then
    LForeground := FOutputEditor.Font.Color
  else
    LForeground := TERMINAL_COLORS[ASegment.Style.Foreground];
  if ASegment.Style.BackgroundRgb >= 0 then
    LBackground := RgbColor(ASegment.Style.BackgroundRgb)
  else if ASegment.Style.Background = tcDefault then
    LBackground := FOutputEditor.Color
  else
    LBackground := TERMINAL_COLORS[ASegment.Style.Background];
  if ASegment.Style.Inverse then
  begin
    LSwapColor := LForeground;
    LForeground := LBackground;
    LBackground := LSwapColor;
  end;
  if (ASegment.Style.Hyperlink <> '') and
    (ASegment.Style.Foreground = tcDefault) and
    (ASegment.Style.ForegroundRgb < 0) then
    LForeground := clHotLight;
  FOutputEditor.SelAttributes.Color := LForeground;
  FOutputEditor.SelAttributes.Style := [];
  if ASegment.Style.Bold then
    FOutputEditor.SelAttributes.Style :=
      FOutputEditor.SelAttributes.Style + [fsBold];
  if ASegment.Style.Italic then
    FOutputEditor.SelAttributes.Style :=
      FOutputEditor.SelAttributes.Style + [fsItalic];
  if ASegment.Style.Underline or (ASegment.Style.Hyperlink <> '') then
    FOutputEditor.SelAttributes.Style :=
      FOutputEditor.SelAttributes.Style + [fsUnderline];
  FillChar(LCharacterFormat, SizeOf(LCharacterFormat), 0);
  LCharacterFormat.cbSize := SizeOf(LCharacterFormat);
  LCharacterFormat.dwMask := CFM_BACKCOLOR;
  LCharacterFormat.crBackColor := ColorToRGB(LBackground);
  SendMessage(
    FOutputEditor.Handle,
    EM_SETCHARFORMAT,
    SCF_SELECTION,
    LPARAM(@LCharacterFormat)
  );
  if ASegment.Style.Hyperlink <> '' then
  begin
    LHyperlink.StartIndex := FOutputEditor.SelStart;
    LHyperlink.TextLength := Length(ASegment.Text);
    LHyperlink.Uri := ASegment.Style.Hyperlink;
    FHyperlinks := FHyperlinks + [LHyperlink];
  end;
  FOutputEditor.SelText := ASegment.Text;
end;

procedure TRadIATerminalFrame.ApplyCurrentTheme;
var
  LThemeName: string;
  LThemingServices: IOTAIDEThemingServices;
begin
  LThemeName := 'light';
  if Supports(BorlandIDEServices, IOTAIDEThemingServices, LThemingServices) then
    if LThemingServices.IDEThemingEnabled then
      LThemeName := LThemingServices.ActiveTheme;
  SetTheme(LThemeName);
end;

procedure TRadIATerminalFrame.SetTheme(const AThemeName: string);
var
  LColors: TRadIAThemeColors;
  LSelectionStart: Integer;
  LSelectionLength: Integer;
  LScrollPosition: TPoint;
begin
  if not Assigned(FOutputEditor) then
    Exit;
  LColors := TRadIAThemeColors.GetColorsForTheme(AThemeName);
  LSelectionStart := FOutputEditor.SelStart;
  LSelectionLength := FOutputEditor.SelLength;
  LScrollPosition := Point(0, 0);
  SendMessage(FOutputEditor.Handle, EM_GETSCROLLPOS, 0, LPARAM(@LScrollPosition));
  FOutputEditor.StyleElements := FOutputEditor.StyleElements - [seClient, seFont];
  FOutputEditor.ParentColor := False;
  FOutputEditor.ParentFont := False;
  FOutputEditor.Color := LColors.InputBgColor;
  FOutputEditor.Font.Color := LColors.TextColor;
  FOutputEditor.DefAttributes.Color := LColors.TextColor;
  RenderOutput;
  FOutputEditor.SelStart := LSelectionStart;
  FOutputEditor.SelLength := LSelectionLength;
  SendMessage(FOutputEditor.Handle, EM_SETSCROLLPOS, 0, LPARAM(@LScrollPosition));
  FOutputEditor.Invalidate;
end;

procedure TRadIATerminalFrame.ApplyDeferredFocus(
  const AGuard: IRadIATerminalLifecycleGuard
);
var
  LCommandHandle: HWND;
  LParentForm: TCustomForm;
begin
  if not AGuard.IsAlive then
    Exit;
  FFocusQueued := False;
  if not Assigned(FCommandEdit) or not Assigned(FCommandEdit.Parent) then
    Exit;
  LParentForm := GetParentForm(FCommandEdit);
  if not Assigned(LParentForm) or not LParentForm.Showing or
    not LParentForm.HandleAllocated or not FCommandEdit.HandleAllocated then
    Exit;
  LCommandHandle := FCommandEdit.Handle;
  if not IsWindow(LCommandHandle) or
    (GetParent(LCommandHandle) = 0) or
    not IsWindowVisible(LCommandHandle) or
    not FCommandEdit.Enabled then
    Exit;
  Winapi.Windows.SetFocus(LCommandHandle);
end;

procedure TRadIATerminalFrame.ClearClick(Sender: TObject);
begin
  FOutputEditor.Clear;
  FScreen.Clear;
  FHyperlinks := nil;
end;

function TRadIATerminalFrame.CanOpenLink(const AUri: string): Boolean;
var
  LDecision: TRadIAConsentDecision;
  LDescriptor: TRadIAToolDescriptor;
  LJson: TJSONObject;
  LRequest: TRadIAToolRequest;
begin
  Result := False;
  if not Assigned(FAuthorizationPolicy) then
  begin
    FStatusLabel.Caption := 'Link authorization policy is unavailable';
    Exit;
  end;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('uri', AUri);
    LRequest := TRadIAToolRequest.Create(
      'OpenTerminalLink',
      LJson.ToJSON,
      TGUID.NewGuid.ToString,
      'terminal',
      'terminal-link',
      GetWorkingDirectory,
      AUri
    );
    LDescriptor := TRadIAToolDescriptor.Create(
      'OpenTerminalLink',
      '1.0.0',
      'Opens a terminal hyperlink in the operating system.',
      '{"type":"object"}',
      '{"type":"object"}',
      trExecution
    ).WithConsentEveryTime;
    LDecision := FAuthorizationPolicy.Authorize(LRequest, LDescriptor);
    Result := LDecision in [
      cdAllowOnce,
      cdAllowToolSession,
      cdAllowSession,
      cdAllowTrustedSession
    ];
    if not Result then
      FStatusLabel.Caption := 'Terminal link was not authorized';
  finally
    LJson.Free;
  end;
end;

function TRadIATerminalFrame.CanRunCommand(
  const AProfile: TRadIATerminalProfile;
  const ACommand: string;
  const AWorkingDirectory: string
): Boolean;
var
  LClientId: string;
  LDecision: TRadIAConsentDecision;
  LDescriptor: TRadIAToolDescriptor;
  LJson: TJSONObject;
  LMcpSettings: TRadIACliMcpClientSettings;
  LMcpStore: TRadIACliMcpSettings;
  LJourney: TRadIAJourneyContextSnapshot;
  LProjectId: string;
  LRequest: TRadIAToolRequest;
  LSessionId: string;
begin
  Result := False;
  if not Assigned(FAuthorizationPolicy) then
  begin
    FStatusLabel.Caption := 'Execution policy is unavailable';
    Exit;
  end;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('command', ACommand);
    LJson.AddPair('profileId', AProfile.Id);
    LJson.AddPair('workingDirectory', AWorkingDirectory);
    if AProfile.Id.StartsWith('ai-') then
    begin
      LClientId := AProfile.Id.Substring(3);
      LMcpStore := TRadIACliMcpSettings.Create;
      try
        LMcpSettings := LMcpStore.Load(LClientId, '', '');
        LJson.AddPair('mcpConfigPath', LMcpSettings.McpConfigPath);
        LJson.AddPair('mcpBridgePath', LMcpSettings.McpBridgePath);
      finally
        LMcpStore.Free;
      end;
    end;
    LSessionId := 'terminal';
    LProjectId := AWorkingDirectory;
    if Assigned(FJourneyContext) and FJourneyContext.TryGetActive(LJourney) and
      SameFileName(ExtractFileDir(LJourney.ProjectId), AWorkingDirectory) then
    begin
      LSessionId := LJourney.JourneyId;
      LProjectId := LJourney.ProjectId;
    end;
    LRequest := TRadIAToolRequest.Create(
      'RunTerminalCommand',
      LJson.ToJSON,
      TGUID.NewGuid.ToString,
      'terminal',
      LSessionId,
      LProjectId,
      AWorkingDirectory
    );
    LDescriptor := TRadIAToolDescriptor.Create(
      'RunTerminalCommand',
      '1.0.0',
      'Authorizes an interactive terminal command.',
      '{"type":"object"}',
      '{"type":"object"}',
      trExecution
    );
    LDecision := FAuthorizationPolicy.Authorize(
      LRequest,
      LDescriptor
    );
    Result := LDecision in [
      cdAllowOnce,
      cdAllowToolSession,
      cdAllowSession,
      cdAllowTrustedSession
    ];
    if not Result then
      FStatusLabel.Caption := 'Terminal command was not authorized';
  finally
    LJson.Free;
  end;
end;

procedure TRadIATerminalFrame.CommandChange(Sender: TObject);
begin
  if FUpdatingHistorySearch then
    Exit;
  FHistorySearchIndex := -1;
  FHistorySearchQuery := '';
  if not Assigned(FSession) or not FSession.IsRunning then
    if Trim(FCommandEdit.Text) = '' then
      FRunButton.Caption := 'Start'
    else
      FRunButton.Caption := 'Run';
end;

function TRadIATerminalFrame.SafeCaretPosition(
  const ALinePosition: NativeInt;
  const AColumn: Integer
): Integer;
var
  LPosition: Int64;
begin
  LPosition := ALinePosition;
  if (LPosition < 0) or (AColumn < 0) or
    (LPosition > High(Integer) - Int64(AColumn)) then
    Exit(-1);
  Result := Integer(LPosition) + AColumn;
end;

procedure TRadIATerminalFrame.CommandKeyDown(
  Sender: TObject;
  var Key: Word;
  Shift: TShiftState
);
var
  LCommand: string;
  LDirectInput: string;
  LNextIndex: Integer;
begin
  if (Key = Ord('V')) and (ssCtrl in Shift) and
    TryHandleClipboardPaste then
  begin
    Key := 0;
    Exit;
  end;
  if FDirectInput and Assigned(FSession) and FSession.IsRunning and
    FSession.IsPseudoTerminal then
  begin
    LDirectInput := TRadIATerminalDirectInput.EncodeKey(
      Key,
      ssShift in Shift,
      ssCtrl in Shift,
      ssAlt in Shift
    );
    if LDirectInput <> '' then
    begin
      FSession.WriteInput(LDirectInput);
      Key := 0;
    end;
    Exit;
  end;
  if (Key = Ord('P')) and (ssCtrl in Shift) then
  begin
    Key := 0;
    FPaletteEdit.SetFocus;
    Exit;
  end;
  if (Key <> Ord('R')) or not (ssCtrl in Shift) then
    Exit;
  Key := 0;
  if FHistorySearchQuery = '' then
    FHistorySearchQuery := FCommandEdit.Text;
  if FHistory.FindPrevious(
    FHistorySearchQuery,
    FHistorySearchIndex,
    LCommand,
    LNextIndex
  ) then
  begin
    FUpdatingHistorySearch := True;
    try
      FCommandEdit.Text := LCommand;
      FCommandEdit.SelStart := Length(LCommand);
    finally
      FUpdatingHistorySearch := False;
    end;
    FHistorySearchIndex := LNextIndex;
    FStatusLabel.Caption := 'Reverse search: ' + FHistorySearchQuery;
  end
  else
    FStatusLabel.Caption := 'No earlier history match';
end;

procedure TRadIATerminalFrame.FilesDropped(
  Sender: TObject;
  const AFiles: TArray<string>
);
begin
  Inc(FDroppedItemCount, Length(AFiles));
  UsePaths(AFiles);
end;

procedure TRadIATerminalFrame.CommandExit(Sender: TObject);
begin
  if FDirectInput and (FindControl(GetFocus) <> FDirectInputButton) then
    SetDirectInput(False);
end;

procedure TRadIATerminalFrame.CommandKeyPress(
  Sender: TObject;
  var Key: Char
);
begin
  if not FDirectInput or not Assigned(FSession) or
    not FSession.IsRunning or not FSession.IsPseudoTerminal then
    Exit;
  if Key >= ' ' then
    FSession.WriteInput(Key);
  Key := #0;
end;

procedure TRadIATerminalFrame.DirectInputClick(Sender: TObject);
begin
  SetDirectInput(not FDirectInput);
end;

procedure TRadIATerminalFrame.EnsureVisibleContent;
var
  LGuard: IRadIATerminalLifecycleGuard;
begin
  RefreshJourneyContext;
  if FFocusQueued or not Supports(
    FLifecycleGuard,
    IRadIATerminalLifecycleGuard,
    LGuard
  ) then
    Exit;
  FFocusQueued := True;
  TThread.Queue(
    nil,
    procedure
    begin
      if LGuard.IsAlive then
        ApplyDeferredFocus(LGuard);
    end
  );
end;

procedure TRadIATerminalFrame.RefreshJourneyContext;
var
  LContext: TRadIAJourneyContextSnapshot;
begin
  if not Assigned(FJourneyLabel) then
    Exit;
  if Assigned(FJourneyContext) and FJourneyContext.TryGetActive(LContext) then
  begin
    FJourneyLabel.Caption := 'Journey: ' + Copy(LContext.JourneyId, 1, 8) +
      ' | Project: ' + ExtractFileName(LContext.ProjectId);
    case LContext.State of
      jasRunning:
        FJourneyLabel.Caption := FJourneyLabel.Caption + ' | Running';
      jasCancellationRequested:
        FJourneyLabel.Caption := FJourneyLabel.Caption + ' | Cancelling';
    end;
    FJourneyLabel.Hint := 'Journey ' + LContext.JourneyId + sLineBreak +
      'Conversation ' + LContext.ConversationId + sLineBreak +
      'Executor ' + LContext.ExecutorId;
  end
  else
  begin
    FJourneyLabel.Caption := 'Journey: Detached';
    FJourneyLabel.Hint :=
      'Use the Journey button or /context in chat to link shared context.';
  end;
end;

procedure TRadIATerminalFrame.FinishCommand(
  const ACommand: string;
  const AProfileId: string;
  const AResult: TRadIACliProcessResult
);
begin
  LogTerminalSession;
  FDirectInputUsed := False;
  FDroppedItemCount := 0;
  FTemporaryImageCount := 0;
  SetDirectInput(False);
  FDirectInputButton.Enabled := False;
  FSession := nil;
  if Assigned(FJourneyContext) then
    FJourneyContext.CompleteActivity;
  RefreshJourneyContext;
  FRunButton.Enabled := True;
  FRunButton.Caption := 'Start';
  FStopButton.Enabled := False;
  FProfileCombo.Enabled := True;
  if AResult.Cancelled then
    FStatusLabel.Caption := 'Cancelled'
  else if AResult.TimedOut then
    FStatusLabel.Caption := 'Timed out'
  else
    FStatusLabel.Caption := Format('Finished with exit code %d', [AResult.ExitCode]);
  if Trim(ACommand) <> '' then
  begin
    FHistory.Add(
      TRadIATerminalHistoryEntry.Create(
        TTimeZone.Local.ToUniversalTime(Now),
        AProfileId,
        ACommand,
        AResult.ExitCode
      )
    );
    FHistory.Save;
    LoadHistory;
  end;
end;

function TRadIATerminalFrame.GetWorkingDirectory: string;
begin
  Result := TRadIAOTAHelper.GetActiveProjectFolder;
  if Result = '' then
    Result := GetCurrentDir;
end;

procedure TRadIATerminalFrame.GetTerminalSize(
  out AColumns: SmallInt;
  out ARows: SmallInt
);
const
  CMinimumColumns = 20;
  CMinimumRows = 5;
var
  LCanvas: TControlCanvas;
  LCharacterHeight: Integer;
  LCharacterWidth: Integer;
begin
  LCanvas := TControlCanvas.Create;
  try
    LCanvas.Control := FOutputEditor;
    LCanvas.Font.Assign(FOutputEditor.Font);
    LCharacterWidth := Max(1, LCanvas.TextWidth('W'));
    LCharacterHeight := Max(1, LCanvas.TextHeight('W'));
  finally
    LCanvas.Free;
  end;
  AColumns := SmallInt(
    Min(
      High(SmallInt),
      Max(CMinimumColumns, FOutputEditor.ClientWidth div LCharacterWidth)
    )
  );
  ARows := SmallInt(
    Min(
      High(SmallInt),
      Max(CMinimumRows, FOutputEditor.ClientHeight div LCharacterHeight)
    )
  );
end;

procedure TRadIATerminalFrame.HistoryChange(Sender: TObject);
var
  LEntries: TArray<TRadIATerminalHistoryEntry>;
  LIndex: Integer;
begin
  LEntries := FHistory.Entries;
  LIndex := FHistoryCombo.ItemIndex;
  if (LIndex >= Low(LEntries)) and (LIndex <= High(LEntries)) then
    FCommandEdit.Text := LEntries[High(LEntries) - LIndex].Command;
end;

procedure TRadIATerminalFrame.HandleRunningInput;
var
  LLineEnding: string;
begin
  if Trim(FCommandEdit.Text) = '' then
    Exit;
  if FSession.IsPseudoTerminal then
    LLineEnding := #13
  else
    LLineEnding := sLineBreak;
  if FSession.WriteInput(
    FScreen.PreparePaste(FCommandEdit.Text) + LLineEnding
  ) then
  begin
    AppendOutput('> ' + FCommandEdit.Text + sLineBreak);
    FCommandEdit.Clear;
    FStatusLabel.Caption := 'Input sent';
  end
  else
    FStatusLabel.Caption := 'Input channel is not ready';
end;

procedure TRadIATerminalFrame.LoadHistory;
var
  LEntries: TArray<TRadIATerminalHistoryEntry>;
  LIndex: Integer;
begin
  FHistory.Load;
  LEntries := FHistory.Entries;
  FHistoryCombo.Items.BeginUpdate;
  try
    FHistoryCombo.Items.Clear;
    for LIndex := High(LEntries) downto Low(LEntries) do
      FHistoryCombo.Items.Add(LEntries[LIndex].Command);
    if FHistoryCombo.Items.Count > 0 then
      FHistoryCombo.ItemIndex := 0;
  finally
    FHistoryCombo.Items.EndUpdate;
  end;
  RefreshPalette;
end;

procedure TRadIATerminalFrame.PaletteChange(Sender: TObject);
var
  LIndex: Integer;
begin
  LIndex := FPaletteCombo.ItemIndex;
  if (LIndex < Low(FPaletteItems)) or (LIndex > High(FPaletteItems)) then
    Exit;
  FCommandEdit.Text := FPaletteItems[LIndex].Command;
  FCommandEdit.SetFocus;
  FCommandEdit.SelStart := Length(FCommandEdit.Text);
end;

procedure TRadIATerminalFrame.PaletteKeyDown(
  Sender: TObject;
  var Key: Word;
  Shift: TShiftState
);
begin
  if (Key = VK_DOWN) and (FPaletteCombo.Items.Count > 0) then
  begin
    Key := 0;
    FPaletteCombo.SetFocus;
    Exit;
  end;
  if (Key = VK_RETURN) and (Length(FPaletteItems) > 0) then
  begin
    Key := 0;
    FPaletteCombo.ItemIndex := 0;
    PaletteChange(FPaletteCombo);
  end;
end;

procedure TRadIATerminalFrame.PaletteQueryChange(Sender: TObject);
begin
  RefreshPalette;
end;

procedure TRadIATerminalFrame.QueueCompletion(
  const AGuard: IRadIATerminalLifecycleGuard;
  const ACommand: string;
  const AProfileId: string;
  const AResult: TRadIACliProcessResult
);
begin
  TThread.Queue(
    nil,
    TThreadProcedure(
      procedure
      begin
        if AGuard.IsAlive then
          Self.FinishCommand(ACommand, AProfileId, AResult);
      end
    )
  );
end;

procedure TRadIATerminalFrame.QueueOutput(
  const AGuard: IRadIATerminalLifecycleGuard;
  const AChunk: string
);
begin
  TThread.Queue(
    nil,
    TThreadProcedure(
      procedure
      begin
        if AGuard.IsAlive then
          Self.AppendOutput(AChunk);
      end
    )
  );
end;

procedure TRadIATerminalFrame.RefreshPalette;
var
  LItem: TRadIATerminalPaletteItem;
begin
  FPaletteItems := TRadIATerminalCatalog.SearchPalette(
    FPaletteEdit.Text,
    FHistory.Entries
  );
  FPaletteCombo.Items.BeginUpdate;
  try
    FPaletteCombo.Items.Clear;
    for LItem in FPaletteItems do
      FPaletteCombo.Items.Add(
        '[' + LItem.Source + '] ' + LItem.Name
      );
    if FPaletteCombo.Items.Count > 0 then
      FPaletteCombo.ItemIndex := 0;
  finally
    FPaletteCombo.Items.EndUpdate;
  end;
end;

procedure TRadIATerminalFrame.RunClick(Sender: TObject);
var
  LColumns: SmallInt;
  LCommand: string;
  LGuard: IRadIATerminalLifecycleGuard;
  LInvocation: TRadIACliInvocation;
  LProfile: TRadIATerminalProfile;
  LProfiles: TArray<TRadIATerminalProfile>;
  LRows: SmallInt;
  LTimeoutMs: Cardinal;
  LWorkingDirectory: string;
begin
  if Assigned(FSession) and FSession.IsRunning then
  begin
    HandleRunningInput;
    Exit;
  end;
  LCommand := Trim(FCommandEdit.Text);
  LProfiles := TRadIATerminalCatalog.Profiles;
  if (FProfileCombo.ItemIndex < Low(LProfiles)) or
    (FProfileCombo.ItemIndex > High(LProfiles)) then
    Exit;
  LProfile := LProfiles[FProfileCombo.ItemIndex];
  LWorkingDirectory := GetWorkingDirectory;
  if not CanRunCommand(LProfile, LCommand, LWorkingDirectory) then
    Exit;
  LInvocation := LProfile.BuildInvocation(LCommand, LWorkingDirectory);
  if LCommand = '' then
    AppendOutput(sLineBreak + '> Start ' + LProfile.DisplayName + sLineBreak)
  else
    AppendOutput(sLineBreak + '> ' + LCommand + sLineBreak);
  FRunButton.Enabled := False;
  FRunButton.Caption := 'Send';
  FStopButton.Enabled := True;
  FProfileCombo.Enabled := False;
  FStatusLabel.Caption := 'Running in ' + LInvocation.WorkingDirectory;
  LGuard := FLifecycleGuard as IRadIATerminalLifecycleGuard;
  GetTerminalSize(LColumns, LRows);
  FScreen.Resize(LColumns);
  if LCommand = '' then
    LTimeoutMs := 0
  else
    LTimeoutMs := 30 * 60 * 1000;
  if TRadIAPseudoTerminalRunner.IsSupported then
    FSession := TRadIAPseudoTerminalRunner.Start(
      LInvocation,
      LColumns,
      LRows,
      LTimeoutMs,
      procedure(AChunk: string)
      begin
        Self.QueueOutput(LGuard, AChunk);
      end,
      procedure(AResult: TRadIACliProcessResult)
      begin
        Self.QueueCompletion(
          LGuard,
          LCommand,
          LProfile.Id,
          AResult
        );
      end
    )
  else
    FSession := TRadIACliProcessRunner.StartInteractive(
      LInvocation,
      LTimeoutMs,
      procedure(AChunk: string)
      begin
        Self.QueueOutput(LGuard, AChunk);
      end,
      procedure(AChunk: string)
      begin
        Self.QueueOutput(LGuard, AChunk);
      end,
      procedure(AResult: TRadIACliProcessResult)
      begin
        Self.QueueCompletion(
          LGuard,
          LCommand,
          LProfile.Id,
          AResult
        );
      end
    );
  FDirectInputButton.Enabled := Assigned(FSession) and
    FSession.IsPseudoTerminal;
  if Assigned(FJourneyContext) then
  begin
    FJourneyContext.BeginActivity;
    RefreshJourneyContext;
  end;
  FRunButton.Enabled := True;
  FCommandEdit.Clear;
  if FSession.IsPseudoTerminal then
    FOutputEditor.SetFocus;
end;

procedure TRadIATerminalFrame.Resize;
var
  LColumns: SmallInt;
  LRows: SmallInt;
begin
  inherited;
  if not Assigned(FOutputEditor) or not Assigned(FSession) or
    not FSession.IsPseudoTerminal then
    Exit;
  GetTerminalSize(LColumns, LRows);
  FScreen.Resize(LColumns);
  FSession.Resize(LColumns, LRows);
end;

procedure TRadIATerminalFrame.SnippetChange(Sender: TObject);
var
  LIndex: Integer;
  LSnippets: TArray<TRadIATerminalSnippet>;
begin
  LIndex := FSnippetCombo.ItemIndex - 1;
  LSnippets := TRadIATerminalCatalog.Snippets;
  if (LIndex >= Low(LSnippets)) and (LIndex <= High(LSnippets)) then
    FCommandEdit.Text := LSnippets[LIndex].Command;
end;

procedure TRadIATerminalFrame.LogTerminalSession;
var
  LSnapshot: TJSONObject;
  LValue: TJSONValue;
begin
  try
    LValue := TJSONObject.ParseJSONValue(FScreen.DiagnosticSnapshotJson);
    try
      if not (LValue is TJSONObject) then
        Exit;
      LSnapshot := TJSONObject(LValue);
      LSnapshot.AddPair(
        'directInputUsed',
        TJSONBool.Create(FDirectInputUsed)
      );
      LSnapshot.AddPair(
        'droppedItemCount',
        TJSONNumber.Create(FDroppedItemCount)
      );
      LSnapshot.AddPair(
        'temporaryImageCount',
        TJSONNumber.Create(FTemporaryImageCount)
      );
      TLogger.Log(LSnapshot.ToJSON, 'TerminalMetrics');
    finally
      LValue.Free;
    end;
  except
    OutputDebugString(PChar('RadIA terminal metrics logging failed.'));
  end;
end;

procedure TRadIATerminalFrame.SetDirectInput(const AEnabled: Boolean);
begin
  FDirectInput := AEnabled and Assigned(FSession) and
    FSession.IsRunning and FSession.IsPseudoTerminal;
  if FDirectInput then
  begin
    FDirectInputUsed := True;
    FDirectInputButton.Caption := 'Direct: on';
    FStatusLabel.Caption := 'Direct input active; keys go to the terminal';
    FCommandEdit.Clear;
    FCommandEdit.SetFocus;
  end
  else
    FDirectInputButton.Caption := 'Direct input';
end;

function TRadIATerminalFrame.TryHandleClipboardPaste: Boolean;
var
  LDropHandle: THandle;
  LFiles: TArray<string>;
  LImageFile: string;
  LText: string;
begin
  Result := False;
  if Clipboard.HasFormat(CF_HDROP) then
  begin
    Clipboard.Open;
    try
      LDropHandle := Clipboard.GetAsHandle(CF_HDROP);
      LFiles := ReadRadIADroppedFiles(LDropHandle);
    finally
      Clipboard.Close;
    end;
    UsePaths(LFiles);
    Exit(True);
  end;
  if Clipboard.HasFormat(CF_BITMAP) or Clipboard.HasFormat(CF_DIB) then
  begin
    if TrySaveClipboardImage(LImageFile) then
      UsePaths([LImageFile]);
    Exit(True);
  end;
  if FDirectInput and Clipboard.HasFormat(CF_UNICODETEXT) then
  begin
    LText := Clipboard.AsText;
    if LText <> '' then
      FSession.WriteInput(FScreen.PreparePaste(LText));
    Exit(True);
  end;
end;

function TRadIATerminalFrame.TrySaveClipboardImage(
  out AFileName: string
): Boolean;
const
  CMaximumImageBytes = 10 * 1024 * 1024;
var
  LBitmap: TBitmap;
  LDirectory: string;
  LEstimatedBytes: Int64;
  LPng: TPngImage;
begin
  Result := False;
  AFileName := '';
  if MessageDlg(
    'Save the clipboard image to a temporary PNG and insert its path?',
    mtConfirmation,
    [mbYes, mbNo],
    0
  ) <> mrYes then
    Exit;
  LBitmap := TBitmap.Create;
  try
    LBitmap.Assign(Clipboard);
    LEstimatedBytes := Int64(LBitmap.Width) * LBitmap.Height * 4;
    if LEstimatedBytes > CMaximumImageBytes then
    begin
      MessageDlg(
        'The clipboard image exceeds the 10 MB terminal limit.',
        mtWarning,
        [mbOK],
        0
      );
      Exit;
    end;
    LDirectory := TPath.Combine(
      TPath.GetTempPath,
      'RadIA\TerminalUploads'
    );
    TDirectory.CreateDirectory(LDirectory);
    AFileName := TPath.Combine(
      LDirectory,
      TGUID.NewGuid.ToString + '.png'
    );
    LPng := TPngImage.Create;
    try
      LPng.Assign(LBitmap);
      LPng.SaveToFile(AFileName);
    finally
      LPng.Free;
    end;
    FTemporaryFiles.Add(AFileName);
    Inc(FTemporaryImageCount);
    Result := True;
  finally
    LBitmap.Free;
  end;
end;

procedure TRadIATerminalFrame.UsePaths(const APaths: TArray<string>);
var
  LFormattedPaths: string;
begin
  LFormattedPaths := TRadIATerminalDropFormatter.FormatPaths(APaths);
  if LFormattedPaths = '' then
    Exit;
  if FDirectInput and Assigned(FSession) and FSession.IsRunning then
  begin
    if MessageDlg(
      'Send the dropped path or paths to the active terminal?',
      mtConfirmation,
      [mbYes, mbNo],
      0
    ) = mrYes then
      FSession.WriteInput(FScreen.PreparePaste(LFormattedPaths));
    Exit;
  end;
  if FCommandEdit.Text <> '' then
    FCommandEdit.Text := FCommandEdit.Text + ' ';
  FCommandEdit.Text := FCommandEdit.Text + LFormattedPaths;
  FCommandEdit.SelStart := Length(FCommandEdit.Text);
  FCommandEdit.SetFocus;
end;

procedure TRadIATerminalFrame.StopClick(Sender: TObject);
begin
  if Assigned(FJourneyContext) then
  begin
    FJourneyContext.RequestCancellation;
    RefreshJourneyContext;
  end;
  if Assigned(FSession) then
    FSession.Cancel;
end;

procedure TRadIATerminalFrame.BuildDiagnosticControls;
begin
  FOpenDiagnosticButton := TButton.Create(Self);
  FOpenDiagnosticButton.Parent := FTopPanel;
  FOpenDiagnosticButton.SetBounds(612, 170, 112, 27);
  FOpenDiagnosticButton.Caption := 'Open error';
  FOpenDiagnosticButton.OnClick := OpenDiagnosticClick;

  FSendDiagnosticButton := TButton.Create(Self);
  FSendDiagnosticButton.Parent := FTopPanel;
  FSendDiagnosticButton.SetBounds(732, 170, 112, 27);
  FSendDiagnosticButton.Caption := 'Send to chat';
  FSendDiagnosticButton.OnClick := SendDiagnosticClick;
end;

procedure TRadIATerminalFrame.SendDiagnosticClick(Sender: TObject);
var
  LDiagnostic: TRadIATerminalDiagnostic;
begin
  if not TryGetSelectedDiagnostic(LDiagnostic) then
  begin
    FStatusLabel.Caption := 'Select a Delphi diagnostic line first';
    Exit;
  end;
  if not Assigned(FMediator) then
  begin
    FStatusLabel.Caption := 'Chat handoff is unavailable';
    Exit;
  end;
  FMediator.RequestPrompt(LDiagnostic.ToChatPrompt(FRedactor), True);
  FStatusLabel.Caption := 'Sanitized diagnostic prepared in chat';
end;

function TRadIATerminalFrame.TryGetSelectedDiagnostic(
  out ADiagnostic: TRadIATerminalDiagnostic
): Boolean;
var
  LCaretLine: Integer;
  LText: string;
begin
  ADiagnostic := Default(TRadIATerminalDiagnostic);
  LText := FOutputEditor.SelText.Trim;
  if TRadIATerminalDiagnosticParser.TryParse(LText, ADiagnostic) then
    Exit(True);
  LCaretLine := FOutputEditor.CaretPos.Y;
  if (LCaretLine < 0) or (LCaretLine >= FOutputEditor.Lines.Count) then
    Exit(False);
  Result := TRadIATerminalDiagnosticParser.TryParse(
    FOutputEditor.Lines[LCaretLine],
    ADiagnostic
  );
end;

procedure TRadIATerminalFrame.OutputMouseDown(
  Sender: TObject;
  Button: TMouseButton;
  Shift: TShiftState;
  X: Integer;
  Y: Integer
);
begin
  SendMouseInput(Button, X, Y, True);
end;

procedure TRadIATerminalFrame.OutputDoubleClick(Sender: TObject);
var
  LHyperlink: TRadIATerminalHyperlink;
  LOpenResult: HINST;
  LPosition: Integer;
begin
  if FScreen.MouseMode <> 0 then
    Exit;
  LPosition := FOutputEditor.SelStart;
  for LHyperlink in FHyperlinks do
  begin
    if (LPosition < LHyperlink.StartIndex) or
      (LPosition >= LHyperlink.StartIndex + LHyperlink.TextLength) then
      Continue;
    if not LHyperlink.Uri.StartsWith('https://', True) and
      not LHyperlink.Uri.StartsWith('http://', True) and
      not LHyperlink.Uri.StartsWith('mailto:', True) then
    begin
      FStatusLabel.Caption := 'Unsupported terminal link scheme';
      Exit;
    end;
    if not CanOpenLink(LHyperlink.Uri) then
      Exit;
    LOpenResult := ShellExecute(
      0,
      'open',
      PChar(LHyperlink.Uri),
      nil,
      nil,
      SW_SHOWNORMAL
    );
    if NativeInt(LOpenResult) <= 32 then
      FStatusLabel.Caption := 'Unable to open terminal link';
    Exit;
  end;
  OpenDiagnosticClick(Sender);
end;

procedure TRadIATerminalFrame.OutputKeyDown(
  Sender: TObject;
  var Key: Word;
  Shift: TShiftState
);
var
  LInput: string;
begin
  if not Assigned(FSession) or not FSession.IsRunning or
    not FSession.IsPseudoTerminal then
    Exit;
  LInput := TRadIATerminalKeyEncoder.EncodeVirtualKey(
    Key,
    ssShift in Shift,
    ssAlt in Shift,
    ssCtrl in Shift
  );
  if LInput = '' then
    Exit;
  if FSession.WriteInput(LInput) then
    Key := 0;
end;

procedure TRadIATerminalFrame.OutputKeyPress(Sender: TObject; var Key: Char);
var
  LInput: string;
begin
  if not Assigned(FSession) or not FSession.IsRunning or
    not FSession.IsPseudoTerminal then
    Exit;
  LInput := TRadIATerminalKeyEncoder.EncodeCharacter(
    Key,
    GetKeyState(VK_MENU) < 0
  );
  if FSession.WriteInput(LInput) then
    Key := #0;
end;

procedure TRadIATerminalFrame.OpenDiagnosticClick(Sender: TObject);
var
  LDiagnostic: TRadIATerminalDiagnostic;
  LFileName: string;
  LResult: TRadIANavigationResult;
begin
  if not TryGetSelectedDiagnostic(LDiagnostic) then
  begin
    FStatusLabel.Caption := 'Select a Delphi diagnostic line first';
    Exit;
  end;
  if not Assigned(FNavigation) then
  begin
    FStatusLabel.Caption := 'IDE navigation is unavailable';
    Exit;
  end;
  LFileName := LDiagnostic.FileName;
  if not TPath.IsPathRooted(LFileName) then
    LFileName := TPath.Combine(GetWorkingDirectory, LFileName);
  LResult := FNavigation.NavigateToFile(
    LFileName,
    LDiagnostic.Line,
    LDiagnostic.Column
  );
  FStatusLabel.Caption := LResult.Message;
end;

procedure TRadIATerminalFrame.OutputMouseUp(
  Sender: TObject;
  Button: TMouseButton;
  Shift: TShiftState;
  X: Integer;
  Y: Integer
);
begin
  SendMouseInput(Button, X, Y, False);
end;

procedure TRadIATerminalFrame.SendMouseInput(
  const AButton: TMouseButton;
  const AHorizontalPosition: Integer;
  const AVerticalPosition: Integer;
  const APressed: Boolean
);
var
  LButtonCode: Integer;
  LDeviceContext: HDC;
  LInput: string;
  LMetrics: TTextMetric;
  LOldFont: HGDIOBJ;
begin
  if not Assigned(FSession) or not FSession.IsRunning or
    (FScreen.MouseMode = 0) then
    Exit;
  case AButton of
    mbLeft:
      LButtonCode := 0;
    mbMiddle:
      LButtonCode := 1;
    mbRight:
      LButtonCode := 2;
  else
    Exit;
  end;
  LDeviceContext := GetDC(FOutputEditor.Handle);
  if LDeviceContext = 0 then
    Exit;
  LOldFont := SelectObject(LDeviceContext, FOutputEditor.Font.Handle);
  try
    if not GetTextMetrics(LDeviceContext, LMetrics) then
      Exit;
    LInput := FScreen.EncodeMouse(
      LButtonCode,
      (AHorizontalPosition div Max(1, LMetrics.tmAveCharWidth)) + 1,
      (AVerticalPosition div Max(1, LMetrics.tmHeight)) + 1,
      APressed
    );
  finally
    SelectObject(LDeviceContext, LOldFont);
    ReleaseDC(FOutputEditor.Handle, LDeviceContext);
  end;
  if LInput <> '' then
    FSession.WriteInput(LInput);
end;

{$IFDEF TESTS}
procedure TRadIATerminalFrame.TestAppendOutput(const AText: string);
begin
  AppendOutput(AText);
end;

function TRadIATerminalFrame.TestJourneyCaption: string;
begin
  RefreshJourneyContext;
  Result := FJourneyLabel.Caption;
end;
{$ENDIF}

{ TRadIATerminalTabsFrame }

procedure TRadIATerminalTabsFrame.AddClick(Sender: TObject);
begin
  AddSession;
end;

procedure TRadIATerminalTabsFrame.CreateWnd;
begin
  inherited;
  if Assigned(FPageControl) and (FPageControl.PageCount = 0) then
    AddSession;
end;

function TRadIATerminalTabsFrame.AddSession: TRadIATerminalFrame;
var
  LTab: TTabSheet;
begin
  Inc(FNextSessionNumber);
  LTab := TTabSheet.Create(FPageControl);
  LTab.PageControl := FPageControl;
  LTab.Caption := 'Terminal ' + FNextSessionNumber.ToString;
  Result := TRadIATerminalFrame.Create(LTab);
  Result.Parent := LTab;
  Result.Align := alClient;
  Result.ApplyCurrentTheme;
  FPageControl.ActivePage := LTab;
  if Showing then
    Result.EnsureVisibleContent;
end;

procedure TRadIATerminalTabsFrame.ApplyCurrentTheme;
var
  LIndex: Integer;
  LSession: TRadIATerminalFrame;
begin
  for LIndex := 0 to FPageControl.PageCount - 1 do
  begin
    LSession := TRadIATerminalFrame(
      FPageControl.Pages[LIndex].Controls[0]
    );
    LSession.ApplyCurrentTheme;
  end;
end;

procedure TRadIATerminalTabsFrame.CloseClick(Sender: TObject);
var
  LPage: TTabSheet;
begin
  if FPageControl.PageCount <= 1 then
    Exit;
  LPage := FPageControl.ActivePage;
  LPage.Free;
  EnsureVisibleContent;
end;

constructor TRadIATerminalTabsFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Align := alClient;

  FToolbar := TPanel.Create(Self);
  FToolbar.Parent := Self;
  FToolbar.Align := alTop;
  FToolbar.Height := 36;
  FToolbar.BevelOuter := bvNone;
  FToolbar.ShowCaption := False;

  FAddButton := TButton.Create(Self);
  FAddButton.Parent := FToolbar;
  FAddButton.SetBounds(8, 4, 110, 27);
  FAddButton.Caption := 'New terminal';
  FAddButton.Hint := 'Create an independent terminal session';
  FAddButton.ShowHint := True;
  FAddButton.OnClick := AddClick;

  FCloseButton := TButton.Create(Self);
  FCloseButton.Parent := FToolbar;
  FCloseButton.SetBounds(126, 4, 110, 27);
  FCloseButton.Caption := 'Close terminal';
  FCloseButton.Hint := 'Cancel and close the active terminal session';
  FCloseButton.ShowHint := True;
  FCloseButton.OnClick := CloseClick;

  FPageControl := TPageControl.Create(Self);
  FPageControl.Parent := Self;
  FPageControl.Align := alClient;
end;

procedure TRadIATerminalTabsFrame.EnsureVisibleContent;
var
  LSession: TRadIATerminalFrame;
begin
  LSession := GetActiveSession;
  if Assigned(LSession) then
  begin
    LSession.EnsureVisibleContent;
    WriteSmokeEvidence(LSession);
  end;
end;

function TRadIATerminalTabsFrame.GetActiveSession:
  TRadIATerminalFrame;
var
  LPage: TTabSheet;
begin
  Result := nil;
  LPage := FPageControl.ActivePage;
  if Assigned(LPage) and (LPage.ControlCount > 0) and
    (LPage.Controls[0] is TRadIATerminalFrame) then
    Result := TRadIATerminalFrame(LPage.Controls[0]);
end;

function TRadIATerminalTabsFrame.HasAccessibleLabels(
  const ASession: TRadIATerminalFrame
): Boolean;
begin
  Result :=
    Assigned(ASession) and
    (ASession.FProfileLabel.Caption <> '') and
    (ASession.FProfileLabel.FocusControl = ASession.FProfileCombo) and
    (ASession.FSnippetLabel.Caption <> '') and
    (ASession.FSnippetLabel.FocusControl = ASession.FSnippetCombo) and
    (ASession.FHistoryLabel.Caption <> '') and
    (ASession.FHistoryLabel.FocusControl = ASession.FHistoryCombo) and
    (ASession.FPaletteLabel.Caption <> '') and
    (ASession.FPaletteLabel.FocusControl = ASession.FPaletteEdit) and
    (ASession.FCommandLabel.Caption <> '') and
    (ASession.FCommandLabel.FocusControl = ASession.FCommandEdit) and
    (ASession.FOutputLabel.Caption <> '') and
    (ASession.FOutputLabel.FocusControl = ASession.FOutputEditor);
end;

function TRadIATerminalTabsFrame.HasCommandInput(
  const ASession: TRadIATerminalFrame
): Boolean;
begin
  Result := ASession.FCommandEdit.Visible and
    ASession.FCommandEdit.Enabled;
end;

function TRadIATerminalTabsFrame.HasOutput(
  const ASession: TRadIATerminalFrame
): Boolean;
begin
  Result := ASession.FOutputEditor.Visible and
    ASession.FOutputEditor.Enabled;
end;

function TRadIATerminalTabsFrame.HasRequiredControls(
  const ASession: TRadIATerminalFrame
): Boolean;
begin
  Result := FAddButton.Visible and
    FCloseButton.Visible and
    ASession.FDirectInputButton.Visible and
    ASession.FRunButton.Visible and
    ASession.FStopButton.Visible and
    ASession.FClearButton.Visible and
    ASession.FOpenDiagnosticButton.Visible and
    ASession.FSendDiagnosticButton.Visible;
end;

function TRadIATerminalTabsFrame.IsAvailableTabStop(
  const AControl: TWinControl
): Boolean;
begin
  Result := AControl.Visible and AControl.Enabled and AControl.TabStop;
end;

function TRadIATerminalTabsFrame.CountTabStops(
  const ASession: TRadIATerminalFrame
): Integer;
begin
  Result := 0;
  if IsAvailableTabStop(FAddButton) then
    Inc(Result);
  if IsAvailableTabStop(FCloseButton) then
    Inc(Result);
  if IsAvailableTabStop(ASession.FProfileCombo) then
    Inc(Result);
  if IsAvailableTabStop(ASession.FSnippetCombo) then
    Inc(Result);
  if IsAvailableTabStop(ASession.FHistoryCombo) then
    Inc(Result);
  if IsAvailableTabStop(ASession.FPaletteEdit) then
    Inc(Result);
  if IsAvailableTabStop(ASession.FPaletteCombo) then
    Inc(Result);
  if IsAvailableTabStop(ASession.FCommandEdit) then
    Inc(Result);
  if IsAvailableTabStop(ASession.FRunButton) then
    Inc(Result);
  if IsAvailableTabStop(ASession.FClearButton) then
    Inc(Result);
  if IsAvailableTabStop(ASession.FOpenDiagnosticButton) then
    Inc(Result);
  if IsAvailableTabStop(ASession.FSendDiagnosticButton) then
    Inc(Result);
  if IsAvailableTabStop(ASession.FOutputEditor) then
    Inc(Result);
end;

procedure TRadIATerminalTabsFrame.WriteSmokeEvidence(
  const ASession: TRadIATerminalFrame
);
var
  LEvidencePath: string;
  LJson: TJSONObject;
  LTabStopCount: Integer;
begin
  LEvidencePath := Trim(
    GetEnvironmentVariable('RADIA_IDE_SMOKE_TERMINAL')
  );
  if (LEvidencePath = '') or SameText(LEvidencePath, '1') then
    Exit;

  LTabStopCount := CountTabStops(ASession);

  LJson := TJSONObject.Create;
  try
    LJson.AddPair('opened', TJSONBool.Create(Showing));
    LJson.AddPair('width', TJSONNumber.Create(Width));
    LJson.AddPair('height', TJSONNumber.Create(Height));
    LJson.AddPair(
      'requiredControlsVisible',
      TJSONBool.Create(HasRequiredControls(ASession))
    );
    LJson.AddPair(
      'commandInputAvailable',
      TJSONBool.Create(HasCommandInput(ASession))
    );
    LJson.AddPair(
      'outputAvailable',
      TJSONBool.Create(HasOutput(ASession))
    );
    LJson.AddPair(
      'paletteAvailable',
      TJSONBool.Create(
        ASession.FPaletteEdit.Visible and
        ASession.FPaletteEdit.Enabled and
        ASession.FPaletteCombo.Visible and
        ASession.FPaletteCombo.Enabled
      )
    );
    LJson.AddPair(
      'paletteItemCount',
      TJSONNumber.Create(ASession.FPaletteCombo.Items.Count)
    );
    LJson.AddPair(
      'profileCount',
      TJSONNumber.Create(ASession.FProfileCombo.Items.Count)
    );
    LJson.AddPair(
      'tabStopCount',
      TJSONNumber.Create(LTabStopCount)
    );
    LJson.AddPair(
      'accessibleLabelsAvailable',
      TJSONBool.Create(HasAccessibleLabels(ASession))
    );
    TDirectory.CreateDirectory(
      TPath.GetDirectoryName(LEvidencePath)
    );
    TFile.WriteAllText(LEvidencePath, LJson.ToJSON, TEncoding.UTF8);
  finally
    LJson.Free;
  end;
end;

{$IFDEF TESTS}
procedure TRadIATerminalTabsFrame.TestAddSession;
begin
  AddClick(Self);
end;

function TRadIATerminalTabsFrame.TestActiveSession: TObject;
begin
  Result := GetActiveSession;
end;

procedure TRadIATerminalTabsFrame.TestCloseSession;
begin
  CloseClick(Self);
end;

function TRadIATerminalTabsFrame.TestSessionCount: Integer;
begin
  Result := FPageControl.PageCount;
end;

function TRadIATerminalTabsFrame.TestAccessibilityReady: Boolean;
begin
  Result := HasAccessibleLabels(GetActiveSession);
end;
{$ENDIF}

end.
