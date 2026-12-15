unit RadIA.Tests.DockWindowIdentity;

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms;

type
  [TestFixture]
  TRadIADockWindowIdentityTests = class
  private
    FForm: TForm;
    FHost: TObject;
    FPreviousShutdown: Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AttachingHostDoesNotCreateNativeWindow;
    [Test]
    procedure FirstNativeWindowReceivesIdentity;
    [Test]
    procedure RecreatedNativeWindowReceivesIdentity;
    [Test]
    procedure ObserverRepairsLostIdentity;
    [Test]
    procedure ReleasingHostRemovesIdentityWithoutClosingWindow;
    [Test]
    procedure NativeWindowCanBeDestroyedBeforeHost;
    [Test]
    procedure ObserverDoesNotRestoreIdentityDuringShutdown;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  RadIA.Core.Types,
  RadIA.OTA.DockableForm;

type
  TRadIATestDockForm = class(TForm)
  public
    procedure RecreateNativeHandle;
  end;

procedure TRadIATestDockForm.RecreateNativeHandle;
begin
  RecreateWnd;
end;

procedure TRadIADockWindowIdentityTests.Setup;
begin
  FPreviousShutdown := GIsShuttingDown;
  GIsShuttingDown := False;
  FForm := TRadIATestDockForm.CreateNew(nil);
  try
    FHost := RadIA.OTA.DockableForm.CreateRadIADockableTestHost(FForm);
  except
    FreeAndNil(FForm);
    raise;
  end;
end;

procedure TRadIADockWindowIdentityTests.TearDown;
begin
  FreeAndNil(FHost);
  FreeAndNil(FForm);
  GIsShuttingDown := FPreviousShutdown;
end;

procedure TRadIADockWindowIdentityTests.AttachingHostDoesNotCreateNativeWindow;
begin
  Assert.IsFalse(FForm.HandleAllocated);
end;

procedure TRadIADockWindowIdentityTests.FirstNativeWindowReceivesIdentity;
begin
  Assert.IsTrue(GetProp(FForm.Handle, 'RadIADockableForm') = 1);
end;

procedure TRadIADockWindowIdentityTests.RecreatedNativeWindowReceivesIdentity;
begin
  FForm.HandleNeeded;
  TRadIATestDockForm(FForm).RecreateNativeHandle;
  Assert.IsTrue(GetProp(FForm.Handle, 'RadIADockableForm') = 1);
end;

procedure TRadIADockWindowIdentityTests.ObserverRepairsLostIdentity;
var
  LDeadline: UInt64;
begin
  RemoveProp(FForm.Handle, 'RadIADockableForm');
  LDeadline := GetTickCount64 + 2500;
  repeat
    Application.ProcessMessages;
    if GetProp(FForm.Handle, 'RadIADockableForm') = 1 then
      Exit;
    Sleep(10);
  until GetTickCount64 >= LDeadline;
  Assert.Fail('The native dock observer did not restore its window identity.');
end;

procedure TRadIADockWindowIdentityTests.ReleasingHostRemovesIdentityWithoutClosingWindow;
var
  LHandle: HWND;
begin
  LHandle := FForm.Handle;
  Assert.IsTrue(GetProp(LHandle, 'RadIADockableForm') = 1);
  FreeAndNil(FHost);
  Assert.IsTrue(IsWindow(LHandle));
  Assert.IsTrue(GetProp(LHandle, 'RadIADockableForm') = 0);
end;

procedure TRadIADockWindowIdentityTests.NativeWindowCanBeDestroyedBeforeHost;
begin
  FForm.HandleNeeded;
  FreeAndNil(FForm);
  Application.ProcessMessages;
  Assert.IsNotNull(FHost);
end;

procedure TRadIADockWindowIdentityTests.ObserverDoesNotRestoreIdentityDuringShutdown;
var
  LDeadline: UInt64;
begin
  RemoveProp(FForm.Handle, 'RadIADockableForm');
  GIsShuttingDown := True;
  LDeadline := GetTickCount64 + 750;
  repeat
    Application.ProcessMessages;
    Sleep(10);
  until GetTickCount64 >= LDeadline;
  Assert.IsTrue(GetProp(FForm.Handle, 'RadIADockableForm') = 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TRadIADockWindowIdentityTests);

end.
