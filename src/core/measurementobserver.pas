unit MeasurementObserver;

interface

uses
  Classes, SysUtils, AnnealTypes;
type

TMeasurementKind = (mkResistance, mkAppliedVoltage);

IMeasurementObserver = interface(IInterface)
['{A9C05D44-34F0-4E59-9FA7-3B4BB7AA2F81}']
procedure Log(
  const Msg: string);

procedure InitializeSetup(
  Status: TSetupStatus);

{ XValue is elapsed seconds for anneal data and sweep voltage for probing data. }
procedure MeasurementPoint(
  XValue: Double;
  Value: Double;
  Kind: TMeasurementKind);

procedure TaskStarted(
);

procedure TaskFinished(
  Result: THardwareResult);

procedure Error(
  const Msg: string);


function ShouldAbort: Boolean;
end;
implementation

end.

