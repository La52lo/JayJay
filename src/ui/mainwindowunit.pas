unit MainWindowUnit;

interface

uses
  Classes, SysUtils, Vcl.Forms,StrUtils, Controls, Graphics, Dialogs, Menus, ComCtrls,
  ExtCtrls, StdCtrls, Contnrs, Winapi.Windows, ProbeConfig, DeviceDialogUnit,
  TaskSelectDialogUnit, AnnealConfig, ResultViewer,logview, threadinghelper,
  MeasurementObserver,AnnealManager,AnnealTypes,nodejunctionmapper,
  System.ImageList, Vcl.ImgList, Vcl.ToolWin, Mitov.VCLTypes,
 System.Types,System.Math,System.Generics.Collections,
  DeviceManagerUnit, Chart4D.Types,Chart4D.Style,Chart4D.VCL, Chart4D.Series,
  Chart4D.Axis,
  Vcl.VirtualImageList, Vcl.BaseImageCollection, Vcl.ImageCollection;

type

  { TMainWindowForm }
  TOperationManager = Record
    IsTaskRunning: Boolean;
    ActiveTask: THardwareTask;
    end;

  TMainWindowForm = class(TForm,IMeasurementObserver)
    IconList: TImageList;
    MainMenu: TMainMenu;
    FileMenuItem: TMenuItem;
    AnnealMenuItem: TMenuItem;
    OpenDeviceMenuItem: TMenuItem;
    AddTaskButton: TToolButton;
    RunBatchButton: TToolButton;
    SaveDeviceMenuItem: TMenuItem;
    SaveAsDeviceMenuItem: TMenuItem;
    ResistanceMenuItem: TMenuItem;
    NewDeviceMenuItem: TMenuItem;
    EquipmentStatusBar: TStatusBar;
    TaskSelectionPopup: TPopupMenu;
    TaskToolBar: TToolBar;
    RunSingleButton: TToolButton;
    ConnectButton: TToolButton;
    DeviceTreeView: TTreeView;
    TreeNodeIcons: TImageList;
    LogButton: TToolButton;
    ToolButton1: TToolButton;
    AbortButton: TToolButton;
    ImageCollection1: TImageCollection;
    VirtualImageList1: TVirtualImageList;
    ImageList1: TImageList;
    Panel1: TPanel;

    procedure AnnealMenuItemClick(Sender: TObject);
    procedure ConnectButtonClick(Sender: TObject);
    procedure DeviceTreeViewDblClick(Sender: TObject);
    procedure DeviceTreeViewDeletion(Sender: TObject; Node: TTreeNode);
    procedure FormDestroy(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FileMenuItemClick(Sender: TObject);
    procedure SaveAsDeviceMenuItemClick(Sender: TObject);
    procedure OpenDeviceMenuItemClick(Sender: TObject);
    procedure NewDeviceMenuItemClick(Sender: TObject);
    procedure ResistanceMenuItemClick(Sender: TObject);
    procedure EquipmentStatusBarDrawPanel(AEquipmentStatusBar: TStatusBar;
      Panel: TStatusPanel; const Rect: TRect);
    procedure TaskToolBarClick(Sender: TObject);
    procedure DeviceTreeViewClick(Sender: TObject);
    procedure AddTaskButtonClick(Sender: TObject);
    procedure RunSingleButtonClick(Sender: TObject);
    procedure RunBatchButtonClick(Sender: TObject);
    procedure DeviceTreeViewChanging(Sender: TObject; Node: TTreeNode;
      var AllowChange: Boolean);
    procedure ToolButton1Click(Sender: TObject);
    procedure LogButtonClick(Sender: TObject);
    procedure DeviceTreeViewEditing(Sender: TObject; Node: TTreeNode;
      var AllowEdit: Boolean);
    procedure DeviceTreeViewEdited(Sender: TObject; Node: TTreeNode;
      var S: string);
    procedure AbortButtonClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  private
    FDeviceNode: TTreeNode;
    FSetupStatus: TSetupStatusManager;
    FCurrentThread: THardwareThread;
    FSelectedTaskNode: TTreeNode;
    FDeviceManager: TDeviceManager;
    FOperationManager: TOperationManager;
    FJunctionNodeList: TObjectList<TJunctionNodeData>;
    FLivePanel: TPanel;
    FVoltagePanel: TPanel;
    FVoltageReadout: TLabel;
    FVoltageChart: TChart4D;
    FVoltageTimer: TTimer;
    FVoltagePoints: TList<TSamplePoint>;
    FVoltageClockOriginMS: UInt64;
    Chart        : TChart4D;
    procedure VoltageTimerTick(Sender: TObject);
    function GetImageIndexForNodeType(ANodeType: TNodeType): Integer;
    function AddNode(AParent: TTreeNode; const ANodeType: TNodeType;
                     const AText: string): TTreeNode;
    procedure OnThreadTerminate(Sender: TObject);
    procedure PopulateDeviceInfo;
    procedure CreateDefaultDevice;
    procedure DispatchTask(TaskPointer:Pointer);
    procedure AddMetadataNodes(ANode: TTreeNode; ACreatedAt, AModifiedAt: TDateTime);
    function AddJunctionNode(ANode: TTreeNode;JunctionEntry:TJunctionEntry):TTreeNode;
    function IsMetadataNode(ANode: TTreeNode): Boolean;
    procedure StopHWThread;
  protected
     { Override TComponent interface methods to disable reference counting }
    function QueryInterface(const IID: TGuid; out Obj): HResult; stdcall;
    function _AddRef: Integer; stdcall;
    function _Release: Integer; stdcall;
  public
    procedure RefreshTreeView;
    { :::::::::: Interface procedures :::::::::: }
    procedure Log(const Msg: string);
    procedure InitializeSetup(Status: TSetupStatus);
    procedure MeasurementPoint(
      XValue: Double;
      Value: Double;
      Kind: TMeasurementKind);
    procedure TaskStarted();
    procedure TaskFinished(Result: THardwareResult);
    procedure Error(const Msg: string);
    function ShouldAbort: Boolean;
  end;
  TNodeTypeDefinition = record
    NodeType: TNodeType;
    ImageIndex: Integer;
    DisplayName: string;
  end;

  PNodeData = ^TNodeData;
  TNodeData = record
    NodeType: TNodeType;
    TaskType: TTaskType;
    Data: Pointer;
  end;

const
  AddTaskUniqueID: Integer = 42;
  NODETYPE_MAP: array[TNodeType] of TNodeTypeDefinition = (
    (NodeType: TNodeType.ntDevice; ImageIndex: 0; DisplayName: 'Device'),
    (NodeType: TNodeType.ntAddTask; ImageIndex: 0; DisplayName: 'Add Task...'),
    (NodeType: TNodeType.ntAnneal; ImageIndex: 1; DisplayName: 'Anneal'),
    (NodeType: TNodeType.ntBatchAnneal; ImageIndex: 1; DisplayName: 'Batch Anneal'),
    (NodeType: TNodeType.ntProbe; ImageIndex: 2; DisplayName: 'Resistance'),
    (NodeType: TNodeType.ntBatchProbe; ImageIndex: 2; DisplayName: 'Batch Probing'),
    (NodeType: TNodeType.ntAnnealConfig; ImageIndex: 3; DisplayName: 'Config'),
    (NodeType: TNodeType.ntAnnealResult; ImageIndex: 4; DisplayName: 'Result'),
    (NodeType: TNodeType.ntProbeConfig; ImageIndex: 3; DisplayName: 'Config'),
    (NodeType: TNodeType.ntProbeResult; ImageIndex: 4; DisplayName: 'Result'),
    (NodeType: TNodeType.ntAnnealedJunction; ImageIndex: 7; DisplayName: 'Junction'),
    (NodeType: TNodeType.ntProbedJunction; ImageIndex: 6; DisplayName: 'Junction')
  );

var
  MainWindowForm: TMainWindowForm;
  {AnnealSetup: TAnnealSetup;}

implementation

{$R *.dfm}

{ TMainWindowForm }

procedure TMainWindowForm.FormCloseQuery(Sender: TObject;
  var CanClose: Boolean);
begin
  if not FDeviceManager.isSaved then
  begin
    case MessageDlg(
      'You have unsaved changes. Quit without saving?',
      mtConfirmation,
      [mbYes, mbNo],
      0) of

      mrYes:
        CanClose := True;

      mrNo:
        CanClose := False;
    end;
  end;
end;

procedure TMainWindowForm.FormCreate(Sender: TObject);
 var
  Style: TChartStyle;
  AxisOptions: TAxisOptions;
begin

  FJunctionNodeList := TObjectList<TJunctionNodeData>.Create(True);
  FVoltagePoints := TList<TSamplePoint>.Create;
  DeviceTreeView.Items.Clear;
  FCurrentThread := nil;
  FSelectedTaskNode := nil;
  FOperationManager.IsTaskRunning:=False;
  {FNodeToJunctionMap:= TTreeArrayMapper.Create; }

  { Enable inline editing }
  DeviceTreeView.ReadOnly := False;
  DeviceTreeView.OnEditing := DeviceTreeViewEditing;
  DeviceTreeView.OnEdited := DeviceTreeViewEdited;

  FLivePanel := TPanel.Create(Self);
  FLivePanel.Parent := Self;
  FLivePanel.Align := alClient;
  FLivePanel.BevelOuter := bvNone;

  FVoltagePanel := TPanel.Create(Self);
  FVoltagePanel.Parent := FLivePanel;
  FVoltagePanel.Align := alBottom;
  FVoltagePanel.Height := 190;
  FVoltagePanel.BevelOuter := bvNone;


  FVoltageReadout := TLabel.Create(Self);
  FVoltageReadout.Parent := FVoltagePanel;
  FVoltageReadout.Align := alTop;
  FVoltageReadout.Height := 48;
  FVoltageReadout.Alignment := taLeftJustify;
  FVoltageReadout.Layout := tlCenter;
  FVoltageReadout.Caption := 'Set Voltage: --.-- V';
  FVoltageReadout.Font.Size := 13;
  FVoltageReadout.Font.Style := [fsBold];
  FVoltageReadout.Margins.Left :=5;
  FVoltageReadout.AlignWithMargins := True;

  FVoltageChart := TChart4D.Create(Self);
  FVoltageChart.Parent := FVoltagePanel;
  FVoltageChart.Align := alClient;
  FVoltageChart.Plot.Kind := TChartKind.Line;
  FVoltageChart.Plot.Title := 'Set Voltage - last 10 seconds';
  AxisOptions := FVoltageChart.Plot.YAxis;
  AxisOptions.LabelSuffix := ' V';
  FVoltageChart.Plot.YAxis := AxisOptions;
  AxisOptions := FVoltageChart.Plot.XAxis;
  AxisOptions.LabelSuffix := ' s';
  FVoltageChart.Plot.XAxis := AxisOptions;

  Chart := TChart4D.Create(Self);
  Chart.Parent := FLivePanel;
  Chart.Align := alClient;

   {$IFDEF RELEASE}
  Style:= Chart.Plot.Style;
  Style.ScaleFactor := 0.7;
  Style.GridColor := $FF404040;
  Chart.Plot.Style := Style;
  DeviceTreeView.Images := ImageList1;
  {$ELSE}

  {$ENDIF}



  Chart.Plot.Kind := TChartKind.Scatter;
  Chart.Plot.Orientation := TChartOrientation.Vertical;
  Chart.Plot.Title := 'Live Graph';
  Chart.Plot.Subtitle := 'Parameter Analyzer';

  Chart.Plot.Title := 'Resistance';

  FVoltageTimer := TTimer.Create(Self);
  FVoltageTimer.Enabled := False;
  FVoltageTimer.Interval := 33;
  FVoltageTimer.OnTimer := VoltageTimerTick;
  { Create default device }
  FSetupStatus.SetupStatus[itAnalyzer].Label_ := 'Device';
  FSetupStatus.SetupStatus[itHeater].Label_ := 'Device';
  FSetupStatus.SetupStatus[itProber].Label_ := 'Device';
  FDeviceManager := TDeviceManager.Create;
  CreateDefaultDevice;
end;

procedure TMainWindowForm.CreateDefaultDevice;
begin
  FDeviceManager.CreateNewDevice('Default Device');
  RefreshTreeView;
end;

procedure TMainWindowForm.DispatchTask(TaskPointer:Pointer);
var FinalTemperature:Double;
begin

   FCurrentThread.ResetAbort;
   DeviceTreeView.Selected := DeviceTreeView.Items.GetFirstNode;
   RunSingleButton.Enabled := False;
   RunBatchButton.Enabled := False;

   case (THardwareTask(TaskPointer)).TaskType of
       TNodeType.ntProbe:
         begin
         TProbeTask(TaskPointer).Result := Default(TProbingResult);
         FCurrentThread.Probe((TProbeTask(TaskPointer)).Config);
         Chart.Plot.Subtitle := 'Resistance by voltage [V]';
         end;
       TNodeType.ntAnneal:
         begin
         TAnnealTask(TaskPointer).Result := Default(TAnnealResult);
         FCurrentThread.Anneal((TAnnealTask(TaskPointer)).Config);
         Chart.Plot.Subtitle := 'Resistance over time [s]';

         end;
       TNodeType.ntBatchAnneal:
         begin
          if MessageDlg(
          'Return stage to room temperature after annealing?',
          TMsgDlgType.mtConfirmation,
          [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo],
          0
          ) = mrYes then
            begin
              FinalTemperature := 22;
            end
        else
            begin
              FinalTemperature := 0;
            end;
         TBatchAnnealTask(TaskPointer).Result := Default(TAnnealResultArray);
         FCurrentThread.AnnealBatch((TBatchAnnealTask(TaskPointer)).Config,
                                          FinalTemperature);
         Chart.Plot.Subtitle := 'Resistance over time [s]';
         end;
       TNodeType.ntBatchProbe:
         begin
         TBatchProbeTask(TaskPointer).Result := Default(TProbingResultArray);
         FCurrentThread.ProbeBatch((TBatchProbeTask(TaskPointer)).Config);
         Chart.Plot.Subtitle := 'Resistance by voltage [V]';
         end;
   end;
end;

procedure TMainWindowForm.PopulateDeviceInfo;
var
  InfoText: string;
begin
  if FDeviceManager.DeviceInfo <> nil then
  begin
    InfoText := Format('Device: %s | Created: %s',
      [FDeviceManager.DeviceInfo.Name,
       FormatDateTime('yyyy-mm-dd hh:nn:ss', FDeviceManager.DeviceInfo.CreatedAt)]);
    EquipmentStatusBar.Panels[0].Text := InfoText;
  end;
end;

function TMainWindowForm.GetImageIndexForNodeType(ANodeType: TNodeType): Integer;
begin
  Result := NODETYPE_MAP[ANodeType].ImageIndex;
end;


function TMainWindowForm.IsMetadataNode(ANode: TTreeNode): Boolean;
begin
  Result := (ANode <> nil) and (ANode.Parent <> nil) and
    ((ANode.Text = 'Created') or (ANode.Text = 'Modified') or
     (ANode.Text = 'Config') or (ANode.Text = 'Result'));
end;

procedure TMainWindowForm.AddMetadataNodes(ANode: TTreeNode; ACreatedAt, AModifiedAt: TDateTime);
var
  ModifiedNode: TTreeNode;
  DisplayTime: String;
begin
  if ANode = nil then Exit;

  //CreatedNode := DeviceTreeView.Items.AddChild(ANode, 'Created: ' + FormatDateTime('yyyy-mm-dd hh:mm:ss', ACreatedAt));
  //CreatedNode.ImageIndex := 5; { Gray info icon }
  //CreatedNode.SelectedIndex := CreatedNode.ImageIndex;
  DisplayTime :=   ifthen(AModifiedAt <> 0, FormatDateTime('yyyy-mm-dd hh:mm:ss',AModifiedAt ),
        FormatDateTime('yyyy-mm-dd hh:mm:ss',ACreatedAt ) );
  ModifiedNode := DeviceTreeView.Items
    .AddChildFirst (ANode,DisplayTime);
  ModifiedNode.ImageIndex := 5; { Gray info icon }
  ModifiedNode.SelectedIndex := ModifiedNode.ImageIndex;
end;

procedure TMainWindowForm.AbortButtonClick(Sender: TObject);
begin
FCurrentThread.AbortOperation;
end;

function TMainWindowForm.AddJunctionNode(ANode: TTreeNode;
                        JunctionEntry:TJunctionEntry):TTreeNode;
var
  CreatedNode: TTreeNode;
begin

  if ANode = nil then Exit(nil);

  CreatedNode := DeviceTreeView.Items.AddChild(ANode, JunctionEntry.Name);
  CreatedNode.ImageIndex := GetImageIndexForNodeType(JunctionEntry.NodeType);
  CreatedNode.SelectedIndex := CreatedNode.ImageIndex;
  FJunctionNodeList.Add(TJunctionNodeData.Create(JunctionEntry));
  CreatedNode.Data := FJunctionNodeList.Last;
  result := CreatedNode;
end;

function TMainWindowForm.AddNode(AParent: TTreeNode; const ANodeType: TNodeType;
  const AText: string): TTreeNode;
var
  ConfigNode, ResultNode: TTreeNode;
begin
  Result := DeviceTreeView.Items.AddChild(AParent, AText);
  Result.ImageIndex := GetImageIndexForNodeType(ANodeType);
  Result.SelectedIndex := Result.ImageIndex;

  { For task nodes, add Config and Result subnodes }
  if ANodeType in [ntAnneal, ntProbe, ntBatchAnneal, ntBatchProbe] then
  begin
    ConfigNode := DeviceTreeView.Items.AddChild(Result, 'Config');
    ConfigNode.ImageIndex := GetImageIndexForNodeType(ntAnnealConfig);
    ConfigNode.SelectedIndex := ConfigNode.ImageIndex;
    {ConfigNode.Data := TStringList.Create;}

    ResultNode := DeviceTreeView.Items.AddChild(Result, 'Result');
    ResultNode.ImageIndex := GetImageIndexForNodeType(ntAnnealResult);
    ResultNode.SelectedIndex := ResultNode.ImageIndex;
  end;
  DeviceTreeView.FullExpand;
end;


procedure TMainWindowForm.NewDeviceMenuItemClick(Sender: TObject);
begin
  if FOperationManager.IsTaskRunning then
  begin
    ShowMessage('Cannot create device while operation is running.');
    Exit;
  end;
    CreateDefaultDevice;
    RefreshTreeView;
end;

function TMainWindowForm.QueryInterface(const IID: TGuid; out Obj): HResult;
begin
  if GetInterface(IID, Obj) then
    Result := S_OK
  else
    Result := E_NOINTERFACE;
end;

function TMainWindowForm._AddRef: Integer;
begin
  Result := -1; // Prevents Delphi from treating your Main Form as a COM object
end;

function TMainWindowForm._Release: Integer;
begin
  Result := -1; // Prevents accidental destruction when interface scope ends
end;


procedure TMainWindowForm.OpenDeviceMenuItemClick(Sender: TObject);
var
  OpenDialog: TOpenDialog;
begin
  if FOperationManager.IsTaskRunning then
  begin
    ShowMessage('Cannot open device while operation is running.');
    Exit;
  end;

  OpenDialog := TOpenDialog.Create(nil);
  try
    OpenDialog.Filter := 'Device files (*.json)|*.json';
    if OpenDialog.Execute then
    begin
      FDeviceManager.LoadDevice(OpenDialog.FileName);
      RefreshTreeView;
    end;
  finally
    OpenDialog.Free;
  end;
end;

procedure TMainWindowForm.SaveAsDeviceMenuItemClick(Sender: TObject);
var
  SaveDialog: TSaveDialog;
begin
  SaveDialog := TSaveDialog.Create(nil);
  try
    SaveDialog.Filter := 'Device files (*.json)|*.json';
    SaveDialog.DefaultExt := 'json';
    if SaveDialog.Execute then
      FDeviceManager.SaveDevice(SaveDialog.FileName);
  finally
    SaveDialog.Free;
  end;
end;

procedure TMainWindowForm.AddTaskButtonClick(Sender: TObject);
var
  TaskType: TNodeType;
  TaskName: string;
  NewHardwareTask: THardwareTask;
begin
  if TaskSelectDialog.ShowTaskSelectDialog(TaskType) then
  begin
    case TaskType of
      TNodeType.ntAnneal:
      begin
        NewHardwareTask := TAnnealTask.Create('',TaskType)
      end;
     TNodeType.ntBatchAnneal:
      begin
        NewHardwareTask := TBatchAnnealTask.Create('',TaskType)
      end;
      TNodeType.ntProbe:
      begin
        NewHardwareTask := TProbeTask.Create('',TaskType)
      end;
      TNodeType.ntBatchProbe:
      begin
        NewHardwareTask := TBatchProbeTask.Create('',TaskType)
      end else exit;
    end;
    TaskName := NewHardwareTask.DisplayName;
    //NewTaskNode := AddNode(FDeviceNode, TaskType, TaskName);
    //NewTaskNode.Data := NewHardwareTask;
    
    { Add metadata subnodes to task }
    //AddMetadataNodes(NewTaskNode, NewHardwareTask.CreatedAt, NewHardwareTask.ExecutedAt);
    
    FDeviceManager.AddTask(NewHardwareTask,TaskName, TaskType);
    RefreshTreeView;
  end;
end;

procedure TMainWindowForm.RunSingleButtonClick(Sender: TObject);
var
  SelectedNode: TTreeNode;
begin
  SelectedNode := DeviceTreeView.Selected;
  if SelectedNode = nil then
  begin
    ShowMessage('Please select a task.');
    Exit;
  end;

  if FOperationManager.IsTaskRunning then
  begin
    ShowMessage('An operation is already running.');
    Exit;
  end;

  { Determine task type and execute }
  if (SelectedNode.Parent <> nil) and (SelectedNode.Parent = FDeviceNode) then
  begin
    ShowMessage('Running task: ' + SelectedNode.Text);
    FOperationManager.ActiveTask := THardwareTask(SelectedNode.Data);
    FOperationManager.IsTaskRunning:=True;
    DispatchTask(SelectedNode.Data);
    { TODO: Implement actual task execution }
    {FCurrentThread.}
  end;
end;

procedure TMainWindowForm.RunBatchButtonClick(Sender: TObject);
var
  SelectedNode: TTreeNode;
begin
  SelectedNode := DeviceTreeView.Selected;
  if SelectedNode = nil then
  begin
    ShowMessage('Please select a batch task.');
    Exit;
  end;

  if FOperationManager.IsTaskRunning then
  begin
    ShowMessage('An operation is already running.');
    Exit;
  end;

  if (SelectedNode.Parent <> nil) and (SelectedNode.Parent = FDeviceNode) then
  begin
    ShowMessage('Running task: ' + SelectedNode.Text);
    FOperationManager.ActiveTask := THardwareTask(SelectedNode.Data);
    FOperationManager.IsTaskRunning:=True;
    DispatchTask(SelectedNode.Data);
    { TODO: Implement actual task execution }
    {FCurrentThread.}
  end;

  { ResultViewerForm.ShowModal;}

end;

procedure TMainWindowForm.DeviceTreeViewDblClick(Sender: TObject);
var
  {SelectedNode: TTreeNode;  }
  AnnealTask : TAnnealTask;
  BatchAnnealTask : TBatchAnnealTask;
  ProbeTask : TProbeTask;
  BatchProbeTask : TBatchProbeTask;
  Task      : THardwareTask;
  AnnealParameters : TAnnealConfig;
  AnnealParameterArray :  TAnnealConfigArray;
  ProbingParameters : TProbingParameters;
  XValues,YValues: TArray<Double>;
  ErrorMsg  : String;
  ErrorCol  : Integer;
  ErrorRow  : Integer;

  P: TPoint;
  Node: TTreeNode;
begin
  {SelectedNode := DeviceTreeView.Selected;
  if SelectedNode = nil then Exit; }
  GetCursorPos(P);
  P := DeviceTreeView.ScreenToClient(P);
  Node := DeviceTreeView.GetNodeAt(P.X, P.Y);
  if not Assigned(Node) then
    Exit;
  { Handle different node types }
  if (Node.Level = 1) or (Node.Level = 0)  then
  begin
    Node.EditText;
  end;
  if Node.Level = 2 then
  begin
    if (Node.Text = 'Config') then
      case THardwareTask(Node.Parent.Data).TaskType of

      TNodeType.ntAnneal:
        begin
        { Open configuration form }
        AnnealTask :=  TAnnealTask(Node.Parent.Data);
        AnnealConfigForm.InitializeFromConfig(
           AnnealTask.Config,Node.Parent.Text);
        if AnnealConfigForm.ShowModal = mrOk then
        begin
          AnnealConfigForm.RowToParamRecord(1,AnnealParameters,
                                            ErrorMsg,ErrorCol);
          if ErrorMsg = '' then
          Begin
          ShowMessage('Configuration saved.');
          AnnealTask.Config := AnnealParameters;
          End Else ShowMessage(ErrorMsg);
        end;
        end;
      TNodeType.ntBatchAnneal:
        begin
          { Open configuration form }
          BatchAnnealTask :=  TBatchAnnealTask(Node.Parent.Data);
          AnnealConfigForm.InitializeFromConfig(
             BatchAnnealTask.Config,Node.Parent.Text);
          if AnnealConfigForm.ShowModal = mrOk then
          begin
            AnnealConfigForm.GridToParamArray(AnnealParameterArray,
                                              ErrorMsg,ErrorRow,ErrorCol);
            if ErrorMsg = '' then
            Begin
            ShowMessage('Configuration saved.');
            BatchAnnealTask.Config := AnnealParameterArray;
            End Else ShowMessage(ErrorMsg);
          end;
        end;
       TNodeType.ntProbe:
         begin
        { Open configuration form }
        ProbeTask :=  TProbeTask(Node.Parent.Data);
        ProbeConfigForm.InitializeFromConfig(
           ProbeTask.Config,Node.Parent.Text);
        if ProbeConfigForm.ShowModal = mrOk then
          begin
            ProbeConfigForm.SaveToConfig(ProbingParameters,
                                              ErrorMsg);
            if ErrorMsg = '' then
            Begin
            ShowMessage('Configuration saved.');
            ProbeTask.Config := ProbingParameters;
            End Else ShowMessage(ErrorMsg);
          end;
        end;
        TNodeType.ntBatchProbe:
         begin
        { Open configuration form }
        BatchProbeTask :=  TBatchProbeTask(Node.Parent.Data);
        ProbeConfigForm.InitializeFromConfig(
           BatchProbeTask.Config,Node.Parent.Text);
        if ProbeConfigForm.ShowModal = mrOk then
          begin
            ProbeConfigForm.SaveToConfig(ProbingParameters,
                                              ErrorMsg);
            if ErrorMsg = '' then
            Begin
            ShowMessage('Configuration saved.');
            BatchProbeTask.Config := ProbingParameters;
            End Else ShowMessage(ErrorMsg);
          end;
        end;
    end
    else if Node.Text = 'Result' then
    begin
      ShowMessage('Displaying result chart for: ' + Node.Parent.Text);
      { TODO: Display result data }
    end
    else if (Node.Data <> nil) and (TObject(Node.Data) is TJunctionNodeData) then
             begin
               Task :=  THardwareTask(Node.Parent.Data);
               Task.GetChartPoints(XValues,YValues,TJunctionNodeData(Node.Data).FEntry.Index);
               ResultViewerForm.PlotData(XValues,YValues);
             end;
  end;
end;

procedure TMainWindowForm.ConnectButtonClick(Sender: TObject);
begin


  if not Assigned(FCurrentThread) then
  begin
       FCurrentThread := THardwareThread.Create(Self);
       FCurrentThread.OnTerminate := Self.OnThreadTerminate;
  end
  else if FOperationManager.IsTaskRunning then
  begin
    ShowMessage('Task Running! Wait for completion.');
  end else
  begin
    StopHWThread;
    ConnectButton.ImageIndex := 6;
    FSetupStatus.DisableAll;
    EquipmentStatusBar.Repaint;
    exit;
  end;

  try
    if not FCurrentThread.Started then
     FCurrentThread.Start;
     FCurrentThread.Initialize;

  except
    on E: Exception do
      ShowMessage('Connection error: ' + E.Message);
  end;
end;


procedure TMainWindowForm.DeviceTreeViewDeletion(Sender: TObject; Node: TTreeNode);
begin
  if Node.Data <> nil then
  begin
    {Dispose(PNodeData(Node.Data));
    Node.Data := nil;}
  end;
end;

procedure TMainWindowForm.StopHWThread;
begin
   if Assigned(FCurrentThread) then
  begin
    FCurrentThread.StopThread;
    FCurrentThread.WaitFor;
    FreeAndNil(FCurrentThread);


  end;
end;

procedure TMainWindowForm.FormDestroy(Sender: TObject);
begin
  FVoltageTimer.Enabled := False;
  StopHWThread;
  FVoltagePoints.Free;
  FJunctionNodeList.Free;
  FDeviceManager.Free;
end;

procedure TMainWindowForm.FileMenuItemClick(Sender: TObject);
begin
  { Menu click handler }
end;

procedure TMainWindowForm.AnnealMenuItemClick(Sender: TObject);
begin
  AddTaskButtonClick(nil);
end;

procedure TMainWindowForm.ResistanceMenuItemClick(Sender: TObject);
begin
  AddTaskButtonClick(nil);
end;

procedure TMainWindowForm.EquipmentStatusBarDrawPanel(AEquipmentStatusBar: TStatusBar;
  Panel: TStatusPanel; const Rect: TRect);
var
  LedRadius: Integer;
  LedX, LedY: Integer;
  TextX, TextY: Integer;
  StatusText: string;
  Instrument: TInstrumentStatus;
begin

  AEquipmentStatusBar.Canvas.Brush.Color := AEquipmentStatusBar.Color;
  AEquipmentStatusBar.Canvas.FillRect(Rect);
  LedRadius := 5;
  LedX := Rect.Left + LedRadius + 6;
  LedY := Rect.Top + ((Rect.Bottom - Rect.Top) div 2);
  AEquipmentStatusBar.Canvas.Pen.Color := clGray;

  for Instrument in FSetupStatus.SetupStatus do

  begin
    if Instrument.OK then
        AEquipmentStatusBar.Canvas.Brush.Color := clLime
    else  AEquipmentStatusBar.Canvas.Brush.Color := clRed;
    AEquipmentStatusBar.Canvas.Ellipse(LedX - LedRadius, LedY - LedRadius,
      LedX + LedRadius, LedY + LedRadius);
    AEquipmentStatusBar.Canvas.Brush.Style := bsClear;
    AEquipmentStatusBar.Canvas.Font.Color := clWindowText;
    StatusText := Instrument.Label_ +' '+ IfThen(Instrument.OK, 'OK', 'NG');
    TextX := LedX + LedRadius + 8;
    TextY := Rect.Top + ((Rect.Bottom - Rect.Top -
      AEquipmentStatusBar.Canvas.TextHeight(StatusText)) div 2);
    AEquipmentStatusBar.Canvas.TextOut(TextX, TextY, StatusText);
    LedX := TextX + AEquipmentStatusBar.Canvas.TextWidth(StatusText) + LedRadius + 12;
  end;
end;

procedure TMainWindowForm.TaskToolBarClick(Sender: TObject);
begin
  { Toolbar click handler }
end;

procedure TMainWindowForm.ToolButton1Click(Sender: TObject);
var
  C: Integer;
  TempArray  : TArray<Double>;
  XTempArray  : TArray<Double>;
begin
//Chart.Plot.AddSeries('Res');
 TempArray := Chart.Plot.Series[0].Values;
 XTempArray := Chart.Plot.Series[0].XValues;
 C := Length(TempArray);
 SetLength(TempArray, C + 1);
 SetLength(XTempArray, C + 1);
 TempArray[High(TempArray)] := 88;
 XTempArray[High(XTempArray)] := 5;
 ;Chart.Plot.Series[0].Values := TempArray;
 ;Chart.Plot.Series[0].XValues := XTempArray;
 Chart.Plot.ClearSeries;
 Chart.Plot.AddSeries('Resistance',TempArray);


end;

procedure TMainWindowForm.DeviceTreeViewChanging(Sender: TObject;
  Node: TTreeNode; var AllowChange: Boolean);
begin
  AllowChange := Node.HasChildren;
end;

procedure TMainWindowForm.DeviceTreeViewClick(Sender: TObject);
var
HardwareTask : THardwareTask;
Node         : TTreeNode;

begin

  if (DeviceTreeView.Selected <> nil) and (DeviceTreeView.Selected.Data <> nil) then
  begin
    Node := DeviceTreeView.Selected;
    RunSingleButton.Enabled := False;
    RunBatchButton.Enabled := False;
    if  Node.Level = 1 then
      begin
      HardwareTask :=  THardwareTask(Node.Data);
      if (HardwareTask.TaskType = TNodeType.ntAnneal) and
        FSetupStatus.SingleAnnealAllowed then
        begin
         RunSingleButton.Enabled := true;
         RunBatchButton.Enabled := False;
         exit;
        end;
      if (HardwareTask.TaskType = TNodeType.ntProbe) and
        FSetupStatus.SingleProbeAllowed then
        begin
         RunSingleButton.Enabled := true;
         RunBatchButton.Enabled := False;
         exit;
        end;
      if (HardwareTask.TaskType = TNodeType.ntBatchProbe) and
        FSetupStatus.BatchProbeAllowed then
        begin
         RunSingleButton.Enabled := False;
         RunBatchButton.Enabled := True;
         exit;
        end;
      if (HardwareTask.TaskType = TNodeType.ntBatchAnneal) and
        FSetupStatus.BatchAnnealAllowed then
        begin
         RunSingleButton.Enabled := False;
         RunBatchButton.Enabled := True;
         exit;
        end;
      end;
  end;
end;

procedure TMainWindowForm.DeviceTreeViewEditing(Sender: TObject; Node: TTreeNode;
  var AllowEdit: Boolean);
begin
  { Only allow editing of device and task nodes, not metadata subnodes }
  AllowEdit := (Node.Data <> nil) and not IsMetadataNode(Node);
  
  { Prevent editing Config/Result nodes }
  if (Node.Text = 'Config')
    or (Node.Text = 'Result')
    or (Node.Text = 'Add Task...')
    then AllowEdit := False;
end;

procedure TMainWindowForm.DeviceTreeViewEdited(Sender: TObject; Node: TTreeNode;
  var S: string);
var
  Task: THardwareTask;
  Device: TDeviceInfo;
begin
  { Validate input }
  if Trim(S) = '' then
  begin
    ShowMessage('Name cannot be empty.');
    S := Node.Text;  { Revert changes }
    Exit;
  end;

  { Update device name }
  if Node = FDeviceNode then
  begin
    Device := TDeviceInfo(Node.Data);
    if Device <> nil then
    begin
      Device.Name := S;
      Device.ModifiedAt := Now;
      {FDeviceManager.SaveDevice('');  Optional: auto-save if filepath set }
      PopulateDeviceInfo;
    end;
  end
  else if Node.Parent = FDeviceNode then
  begin
    { Update task name }
    Task := THardwareTask(Node.Data);
    if Task <> nil then
    begin
      Task.Name := S;
      Task.DisplayName := S;
      {FDeviceManager.SaveDevice('');  Optional: auto-save if filepath set }
    end;
  end;

  Node.Text := S;
end;

procedure TMainWindowForm.RefreshTreeView;
var
 I,J : Integer;
 NewTaskNode :TTreeNode;
 JunctionListing : TJunctionListing;

begin
  DeviceTreeView.Items.Clear;
  if FDeviceManager.DeviceInfo <> nil then
  begin
    FDeviceNode := DeviceTreeView.Items.Add(nil, FDeviceManager.DeviceInfo.Name);
    FDeviceNode.ImageIndex := GetImageIndexForNodeType(ntDevice);
    FDeviceNode.SelectedIndex := FDeviceNode.ImageIndex;
    FDeviceNode.Data := FDeviceManager.DeviceInfo;

    { Add metadata subnodes for device }
    AddMetadataNodes(FDeviceNode, FDeviceManager.DeviceInfo.CreatedAt, FDeviceManager.DeviceInfo.ModifiedAt);
    for I := 0 to FDeviceManager.GetTaskCount-1 do
    begin
        NewTaskNode := AddNode(FDeviceNode, FDeviceManager.GetTask(I).TaskType,
                                             FDeviceManager.GetTask(I).DisplayName);
        NewTaskNode.Data := FDeviceManager.GetTask(I);

        { Add metadata subnodes for each task }
        AddMetadataNodes(NewTaskNode, FDeviceManager.GetTask(I).CreatedAt, FDeviceManager.GetTask(I).ExecutedAt);
        JunctionListing :=  FDeviceManager.GetTask(I).GetJunctionListing;
        For J := 0 To High(JunctionListing) do
          begin
            AddJunctionNode(NewTaskNode,JunctionListing[J]);
          end;
    end;
    FDeviceNode.Expanded := True;
    PopulateDeviceInfo;
  end;
end;

procedure TMainWindowForm.OnThreadTerminate(Sender: TObject);
var
CrashedThread:  THardwareThread;
begin
  CrashedThread := THardwareThread(Sender);
  try
    // Check if the thread crashed
    if Assigned(FCurrentThread.FatalException) then
    begin
      // This executes safely in the UI thread
      if FCurrentThread.FatalException is Exception then
        ShowMessage('Thread crashed: ' + Exception(FCurrentThread.FatalException).Message);
      // 4. CRITICAL CLEANUP: Clear our pointer and free the memory object!
      // Since we are inside the thread's own final event notification,
      // we use DisposeOf / Free on a local scoped variable.
      FCurrentThread := nil;
      CrashedThread.Free;
      ConnectButton.Enabled := True;
    end;
  finally

  end;
end;

procedure TMainWindowForm.Log(const Msg: string);
begin
   LogViewForm.Memo1.Lines.Add(Msg);
end;

procedure TMainWindowForm.LogButtonClick(Sender: TObject);
begin
LogViewForm.Show;

end;

procedure TMainWindowForm.InitializeSetup(
  Status: TSetupStatus);
begin
    FSetupStatus.SetupStatus := Status;
    if FSetupStatus.SingleProbeAllowed then
        ConnectButton.ImageIndex := 2;
    EquipmentStatusBar.Repaint;
end;

procedure TMainWindowForm.MeasurementPoint(
  XValue: Double;
  Value: Double;
  Kind: TMeasurementKind);
var
  C: Integer;
  TempArray  : TArray<Double>;
  XTempArray  : TArray<Double>;
  Point: TSamplePoint;
begin
  case Kind of
    mkResistance:
      begin
        if Chart.Plot.Series.IsEmpty then
          Chart.Plot.AddLineSeries('Resistance', [XValue], [Value])
        else
        begin
          TempArray := Chart.Plot.Series[0].Values;
          XTempArray := Chart.Plot.Series[0].XValues;
          C := Length(TempArray);
          SetLength(TempArray, C + 1);
          SetLength(XTempArray, C + 1);
          TempArray[C] := Value;
          XTempArray[C] := XValue;
          Chart.Plot.Series[0].Values := TempArray;
          Chart.Plot.Series[0].XValues := XTempArray;
          Chart.Invalidate;
        end;
      end;
    mkAppliedVoltage:
      begin
        Point.Time := XValue;
        Point.Value := Value;
        if FVoltagePoints.Count = 0 then
          FVoltageClockOriginMS := GetTickCount64 -
            UInt64(Round(XValue * 1000));
        FVoltagePoints.Add(Point);
        FVoltageReadout.Caption := Format('Set Voltage: %.2f V', [Value]);
        if not FVoltageTimer.Enabled then
          FVoltageTimer.Enabled := True;
      end;
  end;
end;

procedure TMainWindowForm.VoltageTimerTick(Sender: TObject);
var
  CurrentTime, WindowStart, XMax: Double;
  Values, XValues: TArray<Double>;
  ValueList, XValueList: TList<Double>;
  PointIndex: Integer;
  PreviousValue: Double;
  Series: TChartSeries;
  AxisOptions: TAxisOptions;
begin
  if FVoltagePoints.Count = 0 then
    Exit;

  CurrentTime := (GetTickCount64 - FVoltageClockOriginMS) / 1000.0;
  WindowStart := Max(0.0, CurrentTime - 10.0);
  XMax := CurrentTime;
  if XMax <= WindowStart then
    XMax := WindowStart + 0.001;

  while (FVoltagePoints.Count > 1) and
    (FVoltagePoints[1].Time < WindowStart) do
    FVoltagePoints.Delete(0);

  ValueList := TList<Double>.Create;
  XValueList := TList<Double>.Create;
  try
    PreviousValue := FVoltagePoints[0].Value;
    if FVoltagePoints[0].Time < WindowStart then
    begin
      XValueList.Add(WindowStart);
      ValueList.Add(PreviousValue);
    end
    else
    begin
      XValueList.Add(FVoltagePoints[0].Time);
      ValueList.Add(PreviousValue);
    end;

    for PointIndex := 1 to FVoltagePoints.Count - 1 do
    begin
      if FVoltagePoints[PointIndex].Time >= WindowStart then
      begin
        XValueList.Add(FVoltagePoints[PointIndex].Time);
        ValueList.Add(PreviousValue);
        XValueList.Add(FVoltagePoints[PointIndex].Time);
        ValueList.Add(FVoltagePoints[PointIndex].Value);
      end;
      PreviousValue := FVoltagePoints[PointIndex].Value;
    end;

    XValueList.Add(CurrentTime);
    ValueList.Add(PreviousValue);
    XValues := XValueList.ToArray;
    Values := ValueList.ToArray;
  finally
    XValueList.Free;
    ValueList.Free;
  end;

  if FVoltageChart.Plot.Series.IsEmpty then
    Series := FVoltageChart.Plot.AddLineSeries('Set Voltage', XValues, Values)
  else
  begin
    Series := FVoltageChart.Plot.Series[0];
    Series.XValues := XValues;
    Series.Values := Values;
  end;

  AxisOptions := FVoltageChart.Plot.XAxis;
  AxisOptions.MinValue := WindowStart;
  AxisOptions.MaxValue := XMax;
  FVoltageChart.Plot.XAxis := AxisOptions;
  FVoltageChart.Invalidate;
end;

procedure TMainWindowForm.TaskStarted();
 begin
    Chart.Plot.ClearSeries;
    FVoltageChart.Plot.ClearSeries;
    FVoltagePoints.Clear;
    FVoltageReadout.Caption := 'Set Voltage: --.-- V';
    FVoltageTimer.Enabled := False;
 end;

 function TMainWindowForm.ShouldAbort:Boolean;
 begin

 end;

procedure TMainWindowForm.TaskFinished(
  Result: THardwareResult);
 begin
   VoltageTimerTick(nil);
   FVoltageTimer.Enabled := False;
   FOperationManager.ActiveTask.SetResult(Result);
   if (Result.CommandType<> hcAnnealBatchCycle)
    and (Result.CommandType<> hcProbeBatchCycle) then
    begin
      FOperationManager.IsTaskRunning:=False;
      FOperationManager.ActiveTask := nil;
    end;
    if  (Result.CommandType = THardwareCommandType.hcAnnealSingle)
        or  (Result.CommandType = THardwareCommandType.hcAnnealBatch)
        or   (Result.CommandType = THardwareCommandType.hcProbeBatch)
        then   ShowMessage('Operation Complete');

   RefreshTreeView;
 end;


procedure TMainWindowForm.Error(
  const Msg: string);
  begin
    LogViewForm.Memo1.Lines.Add(Msg);
end;

end.
