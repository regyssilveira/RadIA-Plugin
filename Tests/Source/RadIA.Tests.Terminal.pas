unit RadIA.Tests.Terminal;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRadIATerminalTests = class
  private
    FDirectory: string;
    FFileName: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CatalogProvidesShellProfilesAndSnippets;
    [Test]
    procedure CatalogAddsOnlyDetectedGitBashAndAiProfiles;
    [Test]
    procedure ProfileBuildsInvocationWithCommandAsOneArgument;
    [Test]
    procedure EmptyCommandStartsInteractiveProfile;
    [Test]
    procedure InteractiveScriptProfileStartsDetectedCli;
    [Test]
    procedure KeyEncoderSupportsTuiNavigationAndControlKeys;
    [Test]
    procedure HistoryRoundTripPreservesEntries;
    [Test]
    procedure HistoryEnforcesLimit;
    [Test]
    procedure HistoryFindsPreviousMatchingCommands;
    [Test]
    procedure PaletteSearchCombinesSnippetsAndDeduplicatedHistory;
    [Test]
    procedure CorruptedHistoryIsIgnored;
    [Test]
    procedure AnsiParserPreservesStyleAcrossChunks;
    [Test]
    procedure AnsiParserHandlesSplitEscapeSequence;
    [Test]
    procedure AnsiParserResetsStyleAndIgnoresCursorCommand;
    [Test]
    procedure ScreenOverwritesProgressWithCarriageReturn;
    [Test]
    procedure ScreenAppliesCursorMovementAndEraseLine;
    [Test]
    procedure ScreenPreservesStyleAcrossFragmentedCsi;
    [Test]
    procedure ScreenSuppressesOscWindowTitles;
    [Test]
    procedure ScreenResizesAndRejectsInvalidWidth;
    [Test]
    procedure Utf8DecoderPreservesCharactersSplitAcrossReads;
    [Test]
    procedure ScreenUsesDisplayWidthForWideAndCombiningCharacters;
    [Test]
    procedure ScreenReflowsSoftWrapsAndPreservesHardBreaks;
    [Test]
    procedure ScreenSupportsTuiInsertDeleteAndEraseCharacters;
    [Test]
    procedure ScreenSupportsScrollingRegionsAndLineEditing;
    [Test]
    procedure ScreenSupportsReverseIndexWithinScrollingRegion;
    [Test]
    procedure NativeEmulatorPreservesScreenContract;
    [Test]
    procedure ScreenRestoresPrimaryContentAfterAlternateScreen;
    [Test]
    procedure ScreenSupportsExtendedColorsAttributesAndHyperlinks;
    [Test]
    procedure ScreenPreservesTerminalChartGlyphs;
    [Test]
    procedure ScreenNegotiatesBracketedPasteAndMouseInput;
    [Test]
    procedure TerminalFrameCreatesAndDestroysWithoutResourceFailure;
    [Test]
    procedure HiddenDockHostDoesNotFocusTerminalDuringEmbedding;
    [Test]
    procedure TerminalTabsCreateAndCloseIndependentSessions;
    [Test]
    procedure TerminalControlsExposeAccessibleLabels;
    [Test]
    procedure TerminalThemePreservesAnsiContentAndSelection;
    [Test]
    procedure TerminalShortcutIsConfigurableAndBackwardCompatible;
    [Test]
    procedure TerminalDisplaysTheSharedJourney;
    [Test]
    procedure DirectInputEncodesNavigationAndControlKeys;
    [Test]
    procedure DropFormatterQuotesEveryPathWithoutExecutingIt;
    [Test]
    procedure TerminalMetricsExcludeScreenContent;
  end;

implementation

uses
  Winapi.Windows,
  System.DateUtils,
  System.IOUtils,
  System.SysUtils,
  Vcl.Menus,
  Vcl.ComCtrls,
  Vcl.Graphics,
  RadIA.UI.Resources,
  Vcl.Forms,
  RadIA.Core.AgentExecutors,
  RadIA.Core.CliManager,
  RadIA.Core.InlineShortcuts,
  RadIA.Core.Container,
  RadIA.Core.JourneyContext,
  RadIA.Core.PseudoTerminal,
  RadIA.Core.Terminal,
  RadIA.Core.TerminalEmulator,
  RadIA.Core.TerminalScreen,
  RadIA.UI.TerminalFrame;

type
  TRadIATerminalTestEnvironment = class(
    TInterfacedObject,
    IRadIACliEnvironment
  )
  private
    FExistingFiles: TArray<string>;
    FPathEntries: TArray<string>;
  public
    constructor Create(
      const AExistingFiles: TArray<string>;
      const APathEntries: TArray<string>
    );
    function FileExists(const AFileName: string): Boolean;
    function GetPathEntries: TArray<string>;
  end;

constructor TRadIATerminalTestEnvironment.Create(
  const AExistingFiles: TArray<string>;
  const APathEntries: TArray<string>
);
begin
  inherited Create;
  FExistingFiles := AExistingFiles;
  FPathEntries := APathEntries;
end;

function TRadIATerminalTestEnvironment.FileExists(
  const AFileName: string
): Boolean;
var
  LExistingFile: string;
begin
  for LExistingFile in FExistingFiles do
    if SameText(LExistingFile, AFileName) then
      Exit(True);
  Result := False;
end;

function TRadIATerminalTestEnvironment.GetPathEntries: TArray<string>;
begin
  Result := Copy(FPathEntries);
end;

function SegmentsText(
  const ASegments: TArray<TRadIATerminalTextSegment>
): string;
var
  LSegment: TRadIATerminalTextSegment;
begin
  Result := '';
  for LSegment in ASegments do
    Result := Result + LSegment.Text;
end;

procedure TRadIATerminalTests.AnsiParserHandlesSplitEscapeSequence;
var
  LParser: TRadIATerminalAnsiParser;
  LSegments: TArray<TRadIATerminalTextSegment>;
begin
  LParser := TRadIATerminalAnsiParser.Create;
  try
    LSegments := LParser.Feed(#27'[9');
    Assert.AreEqual<Integer>(0, Length(LSegments));
    LSegments := LParser.Feed('2mgreen');
    Assert.AreEqual<Integer>(1, Length(LSegments));
    Assert.AreEqual('green', LSegments[0].Text);
    Assert.AreEqual(
      tcBrightGreen,
      LSegments[0].Style.Foreground
    );
  finally
    LParser.Free;
  end;
end;

procedure TRadIATerminalTests.AnsiParserPreservesStyleAcrossChunks;
var
  LParser: TRadIATerminalAnsiParser;
  LSegments: TArray<TRadIATerminalTextSegment>;
begin
  LParser := TRadIATerminalAnsiParser.Create;
  try
    LSegments := LParser.Feed(#27'[1;31merror');
    Assert.AreEqual<Integer>(1, Length(LSegments));
    Assert.AreEqual(tcRed, LSegments[0].Style.Foreground);
    Assert.IsTrue(LSegments[0].Style.Bold);
    LSegments := LParser.Feed(' continued');
    Assert.AreEqual(' continued', LSegments[0].Text);
    Assert.AreEqual(tcRed, LSegments[0].Style.Foreground);
  finally
    LParser.Free;
  end;
end;

procedure TRadIATerminalTests.AnsiParserResetsStyleAndIgnoresCursorCommand;
var
  LParser: TRadIATerminalAnsiParser;
  LSegments: TArray<TRadIATerminalTextSegment>;
begin
  LParser := TRadIATerminalAnsiParser.Create;
  try
    LSegments := LParser.Feed(
      #27'[34mblue'#27'[0m default'#27'[2Kdone'
    );
    Assert.AreEqual<Integer>(2, Length(LSegments));
    Assert.AreEqual(tcBlue, LSegments[0].Style.Foreground);
    Assert.AreEqual(' defaultdone', LSegments[1].Text);
    Assert.AreEqual(tcDefault, LSegments[1].Style.Foreground);
  finally
    LParser.Free;
  end;
end;

procedure TRadIATerminalTests.CatalogProvidesShellProfilesAndSnippets;
begin
  Assert.IsTrue(Length(TRadIATerminalCatalog.Profiles) >= 2);
  Assert.IsTrue(Length(TRadIATerminalCatalog.Snippets) >= 4);
  Assert.AreEqual(
    'powershell',
    TRadIATerminalCatalog.Profiles[0].Id
  );
end;

procedure TRadIATerminalTests.CorruptedHistoryIsIgnored;
var
  LHistory: TRadIATerminalHistory;
begin
  TFile.WriteAllText(FFileName, '{invalid', TEncoding.UTF8);
  LHistory := TRadIATerminalHistory.Create(FFileName);
  try
    LHistory.Load;
    Assert.AreEqual<Integer>(0, Length(LHistory.Entries));
  finally
    LHistory.Free;
  end;
end;

procedure TRadIATerminalTests.EmptyCommandStartsInteractiveProfile;
var
  LInvocation: TRadIACliInvocation;
  LProfile: TRadIATerminalProfile;
begin
  LProfile := TRadIATerminalCatalog.Profiles[0];
  LInvocation := LProfile.BuildInvocation('', FDirectory);
  Assert.AreEqual('powershell.exe', LInvocation.ExecutablePath);
  Assert.AreEqual<Integer>(4, Length(LInvocation.Arguments));
  Assert.AreEqual('-ExecutionPolicy', LInvocation.Arguments[2]);
  Assert.AreEqual('Bypass', LInvocation.Arguments[3]);
end;

procedure TRadIATerminalTests.InteractiveScriptProfileStartsDetectedCli;
var
  LEnvironment: IRadIACliEnvironment;
  LInvocation: TRadIACliInvocation;
  LProfiles: TArray<TRadIATerminalProfile>;
begin
  LEnvironment := TRadIATerminalTestEnvironment.Create(
    ['C:\Tools\AI\claude.cmd'],
    ['C:\Tools\AI']
  );
  LProfiles := TRadIATerminalCatalog.Profiles(LEnvironment);
  Assert.AreEqual<Integer>(3, Length(LProfiles));
  Assert.AreEqual('ai-claude', LProfiles[2].Id);
  LInvocation := LProfiles[2].BuildInvocation('', FDirectory);
  Assert.AreEqual(GetEnvironmentVariable('ComSpec'), LInvocation.ExecutablePath);
  Assert.AreEqual('/C', LInvocation.Arguments[2]);
  Assert.Contains(LInvocation.Arguments[3], 'claude.cmd');
end;

procedure TRadIATerminalTests.
  KeyEncoderSupportsTuiNavigationAndControlKeys;
begin
  Assert.AreEqual(
    #27'[A',
    TRadIATerminalKeyEncoder.EncodeVirtualKey(VK_UP, False, False, False)
  );
  Assert.AreEqual(
    #27'[1;6D',
    TRadIATerminalKeyEncoder.EncodeVirtualKey(VK_LEFT, True, False, True)
  );
  Assert.AreEqual(
    #3,
    TRadIATerminalKeyEncoder.EncodeVirtualKey(Ord('C'), False, False, True)
  );
  Assert.AreEqual(
    #27'x',
    TRadIATerminalKeyEncoder.EncodeCharacter('x', True)
  );
end;

procedure TRadIATerminalTests.HistoryEnforcesLimit;
var
  LHistory: TRadIATerminalHistory;
begin
  LHistory := TRadIATerminalHistory.Create(FFileName, 2);
  try
    LHistory.Add(
      TRadIATerminalHistoryEntry.Create(Now, 'cmd', 'first', 0)
    );
    LHistory.Add(
      TRadIATerminalHistoryEntry.Create(Now, 'cmd', 'second', 0)
    );
    LHistory.Add(
      TRadIATerminalHistoryEntry.Create(Now, 'cmd', 'third', 0)
    );
    Assert.AreEqual<Integer>(2, Length(LHistory.Entries));
    Assert.AreEqual('second', LHistory.Entries[0].Command);
  finally
    LHistory.Free;
  end;
end;

procedure TRadIATerminalTests.HistoryFindsPreviousMatchingCommands;
var
  LCommand: string;
  LHistory: TRadIATerminalHistory;
  LNextIndex: Integer;
begin
  LHistory := TRadIATerminalHistory.Create(FFileName);
  try
    LHistory.Add(
      TRadIATerminalHistoryEntry.Create(Now, 'cmd', 'git status', 0)
    );
    LHistory.Add(
      TRadIATerminalHistoryEntry.Create(Now, 'cmd', 'build project', 0)
    );
    LHistory.Add(
      TRadIATerminalHistoryEntry.Create(Now, 'cmd', 'git diff', 0)
    );

    Assert.IsTrue(
      LHistory.FindPrevious('GIT', -1, LCommand, LNextIndex)
    );
    Assert.AreEqual('git diff', LCommand);
    Assert.IsTrue(
      LHistory.FindPrevious('git', LNextIndex, LCommand, LNextIndex)
    );
    Assert.AreEqual('git status', LCommand);
    Assert.IsFalse(
      LHistory.FindPrevious('missing', -1, LCommand, LNextIndex)
    );
  finally
    LHistory.Free;
  end;
end;

procedure TRadIATerminalTests.HistoryRoundTripPreservesEntries;
var
  LHistory: TRadIATerminalHistory;
  LReloaded: TRadIATerminalHistory;
begin
  LHistory := TRadIATerminalHistory.Create(FFileName);
  try
    LHistory.Add(
      TRadIATerminalHistoryEntry.Create(
        EncodeDateTime(2026, 8, 4, 12, 30, 0, 0),
        'powershell',
        'git status',
        7
      )
    );
    LHistory.Save;
  finally
    LHistory.Free;
  end;
  LReloaded := TRadIATerminalHistory.Create(FFileName);
  try
    LReloaded.Load;
    Assert.AreEqual<Integer>(1, Length(LReloaded.Entries));
    Assert.AreEqual('git status', LReloaded.Entries[0].Command);
    Assert.AreEqual<Cardinal>(7, LReloaded.Entries[0].ExitCode);
  finally
    LReloaded.Free;
  end;
end;

procedure TRadIATerminalTests.ProfileBuildsInvocationWithCommandAsOneArgument;
var
  LInvocation: TRadIACliInvocation;
  LProfile: TRadIATerminalProfile;
begin
  LProfile := TRadIATerminalCatalog.Profiles[0];
  LInvocation := LProfile.BuildInvocation(
    'Write-Output "hello world"',
    FDirectory
  );
  Assert.AreEqual('powershell.exe', LInvocation.ExecutablePath);
  Assert.AreEqual(
    'Write-Output "hello world"',
    LInvocation.Arguments[High(LInvocation.Arguments)]
  );
  Assert.AreEqual(FDirectory, LInvocation.WorkingDirectory);
end;

procedure TRadIATerminalTests.Setup;
begin
  FDirectory := TPath.Combine(
    TPath.GetTempPath,
    'RadIA-Terminal-' + TGUID.NewGuid.ToString
  );
  TDirectory.CreateDirectory(FDirectory);
  FFileName := TPath.Combine(FDirectory, 'history.json');
end;

procedure TRadIATerminalTests.NativeEmulatorPreservesScreenContract;
var
  LEmulator: IRadIATerminalEmulator;
begin
  LEmulator := TRadIATerminalEmulatorFactory.CreateNative(30);
  LEmulator.Feed('native');
  Assert.AreEqual('native', SegmentsText(LEmulator.RenderSegments));
  Assert.AreEqual(30, LEmulator.Columns);
  LEmulator.Resize(24);
  Assert.AreEqual(24, LEmulator.Columns);
  LEmulator.Clear;
  Assert.AreEqual('', SegmentsText(LEmulator.RenderSegments).Trim);
end;

procedure TRadIATerminalTests.ScreenNegotiatesBracketedPasteAndMouseInput;
var
  LScreen: TRadIATerminalScreen;
begin
  LScreen := TRadIATerminalScreen.Create(80);
  try
    LScreen.Feed(#27'[?2004h' + #27'[?1000h' + #27'[?1006h');
    Assert.IsTrue(LScreen.BracketedPaste);
    Assert.AreEqual(#27'[200~text' + #27'[201~', LScreen.PreparePaste('text'));
    Assert.AreEqual(#27'[<0;4;5M', LScreen.EncodeMouse(0, 4, 5, True));
    Assert.AreEqual(#27'[<0;4;5m', LScreen.EncodeMouse(0, 4, 5, False));
    LScreen.Feed(#27'[?2004l' + #27'[?1006l' + #27'[?1000l');
    Assert.IsFalse(LScreen.BracketedPaste);
    Assert.AreEqual('', LScreen.EncodeMouse(0, 4, 5, True));
  finally
    LScreen.Free;
  end;
end;

procedure TRadIATerminalTests.ScreenRestoresPrimaryContentAfterAlternateScreen;
var
  LScreen: TRadIATerminalScreen;
begin
  LScreen := TRadIATerminalScreen.Create(80);
  try
    LScreen.Feed('primary');
    LScreen.Feed(#27'[?1049h');
    Assert.IsTrue(LScreen.AlternateScreen);
    LScreen.Feed('alternate');
    Assert.AreEqual('alternate', SegmentsText(LScreen.RenderSegments));
    LScreen.Feed(#27'[?1049l');
    Assert.IsFalse(LScreen.AlternateScreen);
    Assert.AreEqual('primary', SegmentsText(LScreen.RenderSegments));
  finally
    LScreen.Free;
  end;
end;

procedure TRadIATerminalTests.ScreenSupportsExtendedColorsAttributesAndHyperlinks;
var
  LScreen: TRadIATerminalScreen;
  LSegments: TArray<TRadIATerminalTextSegment>;
begin
  LScreen := TRadIATerminalScreen.Create(80);
  try
    LScreen.Feed(
      #27'[38;2;10;20;30;48;5;196;3;4;7mX' +
      #27']8;;https://example.test'#7'link' + #27']8;;'#7
    );
    LSegments := LScreen.RenderSegments;
    Assert.AreEqual($0A141E, LSegments[0].Style.ForegroundRgb);
    Assert.AreEqual($FF0000, LSegments[0].Style.BackgroundRgb);
    Assert.IsTrue(LSegments[0].Style.Italic);
    Assert.IsTrue(LSegments[0].Style.Underline);
    Assert.IsTrue(LSegments[0].Style.Inverse);
    Assert.AreEqual('https://example.test', LSegments[1].Style.Hyperlink);
  finally
    LScreen.Free;
  end;
end;

procedure TRadIATerminalTests.ScreenPreservesTerminalChartGlyphs;
var
  LScreen: TRadIATerminalScreen;
  LText: string;
begin
  LScreen := TRadIATerminalScreen.Create(40);
  try
    LText := #$250C#$2500#$2510 + ' ' + #$2588#$2586#$2584#$2582 +
      ' ' + #$28FF#$2847;
    LScreen.Feed(LText);
    Assert.AreEqual(LText, SegmentsText(LScreen.RenderSegments));
    Assert.AreEqual<Integer>(11, LScreen.CursorColumn);
    Assert.AreEqual<Integer>(0, LScreen.CursorRow);
  finally
    LScreen.Free;
  end;
end;

procedure TRadIATerminalTests.ScreenAppliesCursorMovementAndEraseLine;
var
  LScreen: TRadIATerminalScreen;
begin
  LScreen := TRadIATerminalScreen.Create(40);
  try
    LScreen.Feed('first' + sLineBreak + 'second');
    LScreen.Feed(#27'[1A'#13#27'[2Kreplacement');
    Assert.AreEqual(
      'replacement' + sLineBreak + 'second',
      SegmentsText(LScreen.RenderSegments)
    );
  finally
    LScreen.Free;
  end;
end;

procedure TRadIATerminalTests.ScreenOverwritesProgressWithCarriageReturn;
var
  LScreen: TRadIATerminalScreen;
begin
  LScreen := TRadIATerminalScreen.Create(40);
  try
    LScreen.Feed('progress 10%'#13'progress 90%'#27'[K');
    Assert.AreEqual(
      'progress 90%',
      SegmentsText(LScreen.RenderSegments)
    );
    Assert.AreEqual<Integer>(12, LScreen.CursorColumn);
  finally
    LScreen.Free;
  end;
end;

procedure TRadIATerminalTests.ScreenPreservesStyleAcrossFragmentedCsi;
var
  LScreen: TRadIATerminalScreen;
  LSegments: TArray<TRadIATerminalTextSegment>;
begin
  LScreen := TRadIATerminalScreen.Create(40);
  try
    LScreen.Feed(#27'[1;3');
    LScreen.Feed('1mred'#27'[0m plain');
    LSegments := LScreen.RenderSegments;
    Assert.AreEqual<Integer>(2, Length(LSegments));
    Assert.AreEqual('red', LSegments[0].Text);
    Assert.AreEqual(tcRed, LSegments[0].Style.Foreground);
    Assert.IsTrue(LSegments[0].Style.Bold);
    Assert.AreEqual(' plain', LSegments[1].Text);
    Assert.AreEqual(tcDefault, LSegments[1].Style.Foreground);
  finally
    LScreen.Free;
  end;
end;

procedure TRadIATerminalTests.ScreenResizesAndRejectsInvalidWidth;
var
  LScreen: TRadIATerminalScreen;
  LTestMethod: TTestLocalMethod;
begin
  LScreen := TRadIATerminalScreen.Create(40);
  try
    LScreen.Feed('content');
    LScreen.Resize(80);
    Assert.AreEqual<Integer>(80, LScreen.Columns);
    Assert.AreEqual('content', SegmentsText(LScreen.RenderSegments));
    LTestMethod :=
      procedure
      begin
        LScreen.Resize(10);
      end;
    Assert.WillRaise(LTestMethod, EArgumentOutOfRangeException);
  finally
    LScreen.Free;
  end;
end;

procedure TRadIATerminalTests.ScreenSuppressesOscWindowTitles;
var
  LScreen: TRadIATerminalScreen;
begin
  LScreen := TRadIATerminalScreen.Create(40);
  try
    LScreen.Feed('before'#27']0;hidden title');
    LScreen.Feed(#7'after');
    Assert.AreEqual(
      'beforeafter',
      SegmentsText(LScreen.RenderSegments)
    );
    LScreen.Clear;
    LScreen.Feed(#27']2;hidden'#27'\visible');
    Assert.AreEqual(
      'visible',
      SegmentsText(LScreen.RenderSegments)
    );
  finally
    LScreen.Free;
  end;
end;

procedure TRadIATerminalTests.TerminalThemePreservesAnsiContentAndSelection;
var
  LFrame: TRadIATerminalFrame;
  LHost: TForm;
  LEditor: TRichEdit;
  LIndex: Integer;
  LEditorCount: Integer;
  LColors: TRadIAThemeColors;
  LText: string;
begin
  LHost := TForm.CreateNew(nil);
  try
    LFrame := TRadIATerminalFrame.Create(LHost);
    try
      LFrame.Parent := LHost;
      LFrame.HandleNeeded;
      LEditor := nil;
      LEditorCount := 0;
      for LIndex := 0 to LFrame.ComponentCount - 1 do
        if LFrame.Components[LIndex] is TRichEdit then
        begin
          LEditor := TRichEdit(LFrame.Components[LIndex]);
          Inc(LEditorCount);
        end;
      Assert.AreEqual(1, LEditorCount);
      LFrame.TestAppendOutput('plain ' + #27'[31mred' + #27'[0m');
      LText := LEditor.Text;
      LEditor.SelStart := 0;
      LEditor.SelLength := 5;
      LFrame.SetTheme('dark');
      LColors := TRadIAThemeColors.GetColorsForTheme('dark');
      Assert.AreEqual(ColorToRGB(LColors.InputBgColor), ColorToRGB(LEditor.Color));
      Assert.AreEqual(ColorToRGB(LColors.TextColor), ColorToRGB(LEditor.SelAttributes.Color));
      Assert.AreEqual(LText, LEditor.Text);
      Assert.AreEqual(0, LEditor.SelStart);
      Assert.AreEqual(5, LEditor.SelLength);
      LEditor.SelStart := 6;
      LEditor.SelLength := 3;
      Assert.AreEqual(ColorToRGB($000000CC), ColorToRGB(LEditor.SelAttributes.Color));
      LFrame.SetTheme('light');
      Assert.AreEqual(LText, LEditor.Text);
      Assert.AreEqual(6, LEditor.SelStart);
      Assert.AreEqual(3, LEditor.SelLength);
      Assert.AreEqual(ColorToRGB($000000CC), ColorToRGB(LEditor.SelAttributes.Color));
      LEditor.SelStart := 0;
      LEditor.SelLength := 5;
      LColors := TRadIAThemeColors.GetColorsForTheme('light');
      Assert.AreEqual(ColorToRGB(LColors.TextColor), ColorToRGB(LEditor.SelAttributes.Color));
      Assert.AreEqual(ColorToRGB(LColors.InputBgColor), ColorToRGB(LEditor.Color));
    finally
      LFrame.Free;
    end;
  finally
    LHost.Free;
  end;
end;

procedure TRadIATerminalTests.TearDown;
begin
  if TDirectory.Exists(FDirectory) then
    TDirectory.Delete(FDirectory, True);
end;

procedure TRadIATerminalTests.
  HiddenDockHostDoesNotFocusTerminalDuringEmbedding;
var
  LFrame: TRadIATerminalTabsFrame;
  LHost: TForm;
begin
  LHost := TForm.CreateNew(nil);
  try
    LFrame := TRadIATerminalTabsFrame.Create(LHost);
    try
      LFrame.Parent := LHost;
      LFrame.HandleNeeded;
      LFrame.EnsureVisibleContent;
      Assert.IsFalse(LHost.Showing);
      Assert.AreEqual<Integer>(1, LFrame.TestSessionCount);
    finally
      LFrame.Free;
    end;
  finally
    LHost.Free;
  end;
end;

procedure TRadIATerminalTests.
  TerminalFrameCreatesAndDestroysWithoutResourceFailure;
var
  LFrame: TRadIATerminalFrame;
  LHost: TForm;
begin
  LHost := TForm.CreateNew(nil);
  try
    LHost.Show;
    LFrame := TRadIATerminalFrame.Create(LHost);
    try
      LFrame.Parent := LHost;
      Assert.IsTrue(LFrame.HandleAllocated);
    finally
      LFrame.Free;
    end;
  finally
    LHost.Free;
  end;
end;

procedure TRadIATerminalTests.Utf8DecoderPreservesCharactersSplitAcrossReads;
var
  LBytes: TBytes;
  LDecoder: TRadIAUtf8StreamDecoder;
begin
  LBytes := TEncoding.UTF8.GetBytes('A' + #$D83D#$DE80 + #$754C);
  LDecoder := TRadIAUtf8StreamDecoder.Create;
  try
    Assert.AreEqual('A', LDecoder.Decode(Copy(LBytes, 0, 3), 3));
    Assert.AreEqual(
      #$D83D#$DE80 + #$754C,
      LDecoder.Decode(Copy(LBytes, 3, Length(LBytes) - 3), Length(LBytes) - 3)
    );
    Assert.AreEqual('', LDecoder.Flush);
  finally
    LDecoder.Free;
  end;
end;

procedure TRadIATerminalTests.
  ScreenUsesDisplayWidthForWideAndCombiningCharacters;
var
  LScreen: TRadIATerminalScreen;
begin
  LScreen := TRadIATerminalScreen.Create(40);
  try
    LScreen.Feed('A' + #$754C + 'e'#$0301 + #$D83D#$DE80);
    Assert.AreEqual<Integer>(6, LScreen.CursorColumn);
    Assert.AreEqual(
      'A' + #$754C + 'e'#$0301 + #$D83D#$DE80,
      SegmentsText(LScreen.RenderSegments)
    );
  finally
    LScreen.Free;
  end;
end;

procedure TRadIATerminalTests.ScreenReflowsSoftWrapsAndPreservesHardBreaks;
const
  CFirstLine = '123456789012345678901234567890';
var
  LScreen: TRadIATerminalScreen;
begin
  LScreen := TRadIATerminalScreen.Create(40);
  try
    LScreen.Feed(CFirstLine + sLineBreak + 'hard break');
    LScreen.Resize(20);
    Assert.AreEqual(
      '12345678901234567890' + sLineBreak +
      '1234567890' + sLineBreak + 'hard break',
      SegmentsText(LScreen.RenderSegments)
    );
    LScreen.Resize(40);
    Assert.AreEqual(
      CFirstLine + sLineBreak + 'hard break',
      SegmentsText(LScreen.RenderSegments)
    );
  finally
    LScreen.Free;
  end;
end;

procedure TRadIATerminalTests.
  ScreenSupportsTuiInsertDeleteAndEraseCharacters;
var
  LScreen: TRadIATerminalScreen;
begin
  LScreen := TRadIATerminalScreen.Create(40);
  try
    LScreen.Feed('abcdef'#13#27'[3C'#27'[2@XY');
    Assert.AreEqual('abcXYdef', SegmentsText(LScreen.RenderSegments));
    LScreen.Feed(#13#27'[3C'#27'[2P');
    Assert.AreEqual('abcdef', SegmentsText(LScreen.RenderSegments));
    LScreen.Feed(#13#27'[2C'#27'[2X');
    Assert.AreEqual('ab  ef', SegmentsText(LScreen.RenderSegments));
  finally
    LScreen.Free;
  end;
end;

procedure TRadIATerminalTests.
  ScreenSupportsScrollingRegionsAndLineEditing;
var
  LScreen: TRadIATerminalScreen;
begin
  LScreen := TRadIATerminalScreen.Create(40);
  try
    LScreen.Feed('1'#13#10'2'#13#10'3'#13#10'4'#13#10'5');
    LScreen.Feed(#27'[2;4r'#27'[3;1H'#27'[L' + 'X');
    Assert.AreEqual(
      '1' + sLineBreak + '2' + sLineBreak + 'X' + sLineBreak +
      '3' + sLineBreak + '5',
      SegmentsText(LScreen.RenderSegments)
    );
    LScreen.Feed(#27'[3;1H'#27'[M');
    Assert.AreEqual(
      '1' + sLineBreak + '2' + sLineBreak + '3' + sLineBreak +
      sLineBreak + '5',
      SegmentsText(LScreen.RenderSegments)
    );
    LScreen.Feed(#27'[4;1H' + 'Q'#10);
    Assert.AreEqual(
      '1' + sLineBreak + '3' + sLineBreak + 'Q' + sLineBreak +
      sLineBreak + '5',
      SegmentsText(LScreen.RenderSegments)
    );
  finally
    LScreen.Free;
  end;
end;

procedure TRadIATerminalTests.DirectInputEncodesNavigationAndControlKeys;
begin
  Assert.AreEqual(
    #27'[A',
    TRadIATerminalDirectInput.EncodeKey($26, False, False, False)
  );
  Assert.AreEqual(
    #27'[Z',
    TRadIATerminalDirectInput.EncodeKey($09, True, False, False)
  );
  Assert.AreEqual(
    #3,
    TRadIATerminalDirectInput.EncodeKey(Ord('C'), False, True, False)
  );
  Assert.AreEqual(
    #27#3,
    TRadIATerminalDirectInput.EncodeKey(Ord('C'), False, True, True)
  );
  Assert.AreEqual(
    #27'[24~',
    TRadIATerminalDirectInput.EncodeKey($7B, False, False, False)
  );
end;

procedure TRadIATerminalTests.DropFormatterQuotesEveryPathWithoutExecutingIt;
begin
  Assert.AreEqual(
    '"C:\path with space\one.pas" "D:\two.png"',
    TRadIATerminalDropFormatter.FormatPaths(
      ['C:\path with space\one.pas', 'D:\two.png']
    )
  );
end;

procedure TRadIATerminalTests.TerminalMetricsExcludeScreenContent;
var
  LMetrics: string;
  LScreen: TRadIATerminalScreen;
begin
  LScreen := TRadIATerminalScreen.Create(40);
  try
    LScreen.Feed('sensitive terminal content'#27'[?2004h');
    LMetrics := LScreen.DiagnosticSnapshotJson;
    Assert.Contains(LMetrics, '"event":"terminalSession"');
    Assert.Contains(LMetrics, '"bracketedPaste":true');
    Assert.DoesNotContain(LMetrics, 'sensitive terminal content');
  finally
    LScreen.Free;
  end;
end;

procedure TRadIATerminalTests.
  ScreenSupportsReverseIndexWithinScrollingRegion;
var
  LScreen: TRadIATerminalScreen;
begin
  LScreen := TRadIATerminalScreen.Create(40);
  try
    LScreen.Feed('1'#13#10'2'#13#10'3'#13#10'4'#13#10'5');
    LScreen.Feed(#27'[2;4r'#27'[2;1H'#27'M' + 'X');
    Assert.AreEqual(
      '1' + sLineBreak + 'X' + sLineBreak + '2' + sLineBreak +
      '3' + sLineBreak + '5',
      SegmentsText(LScreen.RenderSegments)
    );
  finally
    LScreen.Free;
  end;
end;

procedure TRadIATerminalTests.TerminalDisplaysTheSharedJourney;
var
  LCoordinator: IRadIAJourneyContextCoordinator;
  LFrame: TRadIATerminalFrame;
  LHost: TForm;
  LPrevious: IRadIAJourneyContextCoordinator;
begin
  TRadIAContainer.TryResolve<IRadIAJourneyContextCoordinator>(LPrevious);
  LCoordinator := TRadIAJourneyContextCoordinator.Create;
  LCoordinator.Activate('chat-1', 'C:\project\sample.dproj', 'native');
  TRadIAContainer.Register<IRadIAJourneyContextCoordinator>(LCoordinator);
  LHost := TForm.CreateNew(nil);
  try
    LFrame := TRadIATerminalFrame.Create(LHost);
    try
      LFrame.Parent := LHost;
      LFrame.HandleNeeded;
      Assert.Contains(LFrame.TestJourneyCaption, 'Journey: ');
      Assert.Contains(LFrame.TestJourneyCaption, 'sample.dproj');
    finally
      LFrame.Free;
    end;
  finally
    LHost.Free;
    if Assigned(LPrevious) then
      TRadIAContainer.Register<IRadIAJourneyContextCoordinator>(LPrevious);
  end;
end;

procedure TRadIATerminalTests.
  TerminalTabsCreateAndCloseIndependentSessions;
var
  LFrame: TRadIATerminalTabsFrame;
  LFirstSession: TObject;
  LHost: TForm;
begin
  LHost := TForm.CreateNew(nil);
  try
    LHost.Show;
    LFrame := TRadIATerminalTabsFrame.Create(LHost);
    try
      LFrame.Parent := LHost;
      Assert.AreEqual<Integer>(1, LFrame.TestSessionCount);
      LFirstSession := LFrame.TestActiveSession;
      Assert.IsNotNull(LFirstSession);
      LFrame.TestAddSession;
      Assert.AreEqual<Integer>(2, LFrame.TestSessionCount);
      Assert.IsFalse(LFirstSession = LFrame.TestActiveSession);
      LFrame.TestCloseSession;
      Assert.AreEqual<Integer>(1, LFrame.TestSessionCount);
      LFrame.TestCloseSession;
      Assert.AreEqual<Integer>(1, LFrame.TestSessionCount);
    finally
      LFrame.Free;
    end;
  finally
    LHost.Free;
  end;
end;

procedure TRadIATerminalTests.TerminalControlsExposeAccessibleLabels;
var
  LFrame: TRadIATerminalTabsFrame;
  LHost: TForm;
begin
  LHost := TForm.CreateNew(nil);
  try
    LHost.Show;
    LFrame := TRadIATerminalTabsFrame.Create(LHost);
    try
      LFrame.Parent := LHost;
      Assert.IsTrue(LFrame.TestAccessibilityReady);
    finally
      LFrame.Free;
    end;
  finally
    LHost.Free;
  end;
end;

procedure TRadIATerminalTests.
  PaletteSearchCombinesSnippetsAndDeduplicatedHistory;
var
  LHistory: TArray<TRadIATerminalHistoryEntry>;
  LItems: TArray<TRadIATerminalPaletteItem>;
begin
  LHistory := [
    TRadIATerminalHistoryEntry.Create(
      Now,
      'powershell',
      'git status --short',
      0
    ),
    TRadIATerminalHistoryEntry.Create(
      Now,
      'powershell',
      'git branch --show-current',
      0
    )
  ];
  LItems := TRadIATerminalCatalog.SearchPalette('git', LHistory);
  Assert.AreEqual<Integer>(3, Length(LItems));
  Assert.AreEqual('snippet', LItems[0].Source);
  Assert.AreEqual('history', LItems[High(LItems)].Source);
  Assert.AreEqual(
    'git branch --show-current',
    LItems[High(LItems)].Command
  );
  LItems := TRadIATerminalCatalog.SearchPalette('missing', LHistory);
  Assert.AreEqual<Integer>(0, Length(LItems));
end;

procedure TRadIATerminalTests.
  CatalogAddsOnlyDetectedGitBashAndAiProfiles;
var
  LEnvironment: IRadIACliEnvironment;
  LInvocation: TRadIACliInvocation;
  LProfiles: TArray<TRadIATerminalProfile>;
begin
  LEnvironment := TRadIATerminalTestEnvironment.Create(
    [
      'C:\Tools\Git\bin\bash.exe',
      'C:\Tools\AI\codex.cmd',
      'C:\Tools\AI\gemini.exe'
    ],
    ['C:\Tools\Git\bin', 'C:\Tools\AI']
  );
  LProfiles := TRadIATerminalCatalog.Profiles(LEnvironment);
  Assert.AreEqual<Integer>(5, Length(LProfiles));
  Assert.AreEqual('git-bash', LProfiles[2].Id);
  Assert.AreEqual('ai-codex', LProfiles[3].Id);
  Assert.AreEqual('ai-gemini', LProfiles[4].Id);
  LInvocation := LProfiles[3].BuildInvocation('inspect this', FDirectory);
  Assert.AreEqual(GetEnvironmentVariable('ComSpec'), LInvocation.ExecutablePath);
  Assert.Contains(
    LInvocation.Arguments[High(LInvocation.Arguments)],
    'codex.cmd'
  );
end;

procedure TRadIATerminalTests.
  TerminalShortcutIsConfigurableAndBackwardCompatible;
var
  LError: string;
  LProfile: TRadIAInlineShortcutProfile;
begin
  Assert.IsTrue(
    TRadIAInlineShortcutProfile.TryParse(
      'request=Ctrl+Alt+Space; accept=Ctrl+Alt+Right; ' +
      'nextWord=Ctrl+Alt+Down; alternative=Ctrl+Alt+]; ' +
      'reject=Ctrl+Alt+Backspace',
      LProfile,
      LError
    ),
    LError
  );
  Assert.AreEqual<Integer>(
    Integer(TextToShortCut('Ctrl+Alt+T')),
    Integer(LProfile.ShortcutFor(isaTerminal))
  );
  Assert.AreEqual<Integer>(
    Integer(TextToShortCut('Ctrl+Alt+Enter')),
    Integer(LProfile.ShortcutFor(isaReviewAccept))
  );
  Assert.AreEqual<Integer>(
    Integer(TextToShortCut('Ctrl+Alt+R')),
    Integer(LProfile.ShortcutFor(isaReviewReject))
  );
  Assert.AreEqual<Integer>(
    Integer(TextToShortCut('Ctrl+Alt+PgDn')),
    Integer(LProfile.ShortcutFor(isaReviewNext))
  );
  Assert.AreEqual<Integer>(
    Integer(TextToShortCut('Ctrl+Alt+PgUp')),
    Integer(LProfile.ShortcutFor(isaReviewPrevious))
  );
  Assert.AreEqual<Integer>(
    Integer(TextToShortCut('Ctrl+Alt+E')),
    Integer(LProfile.ShortcutFor(isaReviewEdit))
  );
  Assert.AreEqual<Integer>(
    Integer(TextToShortCut('Ctrl+Alt+I')),
    Integer(LProfile.ShortcutFor(isaReviewExplain))
  );
  Assert.AreEqual<Integer>(
    Integer(TextToShortCut('Ctrl+Alt+A')),
    Integer(LProfile.ShortcutFor(isaReviewApply))
  );
  Assert.AreEqual<Integer>(
    Integer(TextToShortCut('Ctrl+Alt+Del')),
    Integer(LProfile.ShortcutFor(isaReviewClear))
  );
  Assert.IsTrue(
    TRadIAInlineShortcutProfile.TryParse(
      'request=Ctrl+Alt+Space; accept=Ctrl+Alt+Right; ' +
      'nextWord=Ctrl+Alt+Down; alternative=Ctrl+Alt+]; ' +
      'reject=Ctrl+Alt+Backspace; terminal=Ctrl+Shift+T',
      LProfile,
      LError
    ),
    LError
  );
  Assert.AreEqual<Integer>(
    Integer(TextToShortCut('Ctrl+Shift+T')),
    Integer(LProfile.ShortcutFor(isaTerminal))
  );
  Assert.IsFalse(
    TRadIAInlineShortcutProfile.TryParse(
      'request=Ctrl+Alt+Space; accept=Ctrl+Alt+Right; ' +
      'nextWord=Ctrl+Alt+Down; alternative=Ctrl+Alt+]; ' +
      'reject=Ctrl+Alt+Backspace; terminal=Ctrl+Alt+Space',
      LProfile,
      LError
    )
  );
  Assert.Contains(LError, 'must be unique');
end;

initialization
  TDUnitX.RegisterTestFixture(TRadIATerminalTests);

end.
