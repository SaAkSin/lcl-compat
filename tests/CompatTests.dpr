{ Checks the functions without a screen, by what they draw. }
program CompatTests;

{$APPTYPE CONSOLE}

uses
  SysUtils, Classes, Types, Vcl.Backend, Vcl.Backend.Headless, Vcl.Graphics, Vcl.Controls,
  Vcl.Forms, LCLType, LCLIntf;

var
  Checks, Failed: Integer;
  Log: TRecordingContext;
  Canvas: TCanvas;

procedure Check(Good: Boolean; const Name: string);
begin
  Inc(Checks);
  if Good then Exit;
  Inc(Failed);
  WriteLn('FAILED ', Name);
end;

{ What was drawn since the last call, on one line }
procedure CheckLog(const Wanted, Name: string);
var
  Got: string;
begin
  Got := Trim(StringReplace(Log.Log.Text, LineEnding, '; ', [rfReplaceAll]));
  Log.Log.Clear;
  Check(Got = Wanted, Name + ': got ' + Got);
end;

procedure TestRegions;
var
  A, B, C: HRGN;
  R: TRect;
begin
  A := CreateRectRgn(0, 0, 100, 100);
  B := CreateRectRgn(50, 50, 200, 200);
  C := CreateRectRgn(0, 0, 0, 0);
  Check(CombineRgn(C, A, B, RGN_AND) = SIMPLEREGION, 'and');
  GetRgnBox(C, R);
  Check(R = Rect(50, 50, 100, 100), 'box of and');
  Check(CombineRgn(C, A, B, RGN_DIFF) = COMPLEXREGION, 'difference');
  Check(PtInRegion(C, 10, 90) and PtInRegion(C, 90, 10), 'in the difference');
  Check(not PtInRegion(C, 60, 60), 'not in the difference');
  Check(CombineRgn(C, A, A, RGN_DIFF) = NULLREGION, 'nothing');
  Check(CombineRgn(C, A, B, RGN_OR) = COMPLEXREGION, 'or');
  DeleteObject(C);
  C := CreateEllipticRgnIndirect(Rect(0, 0, 100, 100));
  Check(PtInRegion(C, 50, 50) and not PtInRegion(C, 3, 3), 'ellipse');
  DeleteObject(C);
  DeleteObject(B);
  DeleteObject(A);
end;

procedure TestClipping;
var
  Region: HRGN;
  R: TRect;
begin
  Check(IntersectClipRect(Canvas.Handle, 10, 10, 60, 60) = SIMPLEREGION, 'clip');
  IntersectClipRect(Canvas.Handle, 0, 0, 30, 90);
  GetClipBox(Canvas.Handle, R);
  Check(R = Rect(10, 10, 30, 60), 'clip box');
  Log.Log.Clear;
  Region := CreateRectRgn(0, 0, 5, 5);
  SelectClipRgn(Canvas.Handle, Region);
  CheckLog('restore; save; clip 0,0,5,5; translate 0,0;', 'select region');
  DeleteObject(Region);
  SetWindowOrgEx(Canvas.Handle, 3, 4, nil);
  CheckLog('restore; save; clip 0,0,5,5; translate -3,-4;', 'origin');
  GetClipBox(Canvas.Handle, R);
  Check(R = Rect(3, 4, 8, 9), 'clip box with an origin');
  ReleaseCanvas(Canvas);
  CheckLog('restore;', 'release');
  Region := CreateRectRgn(0, 0, 0, 0);
  Check(GetClipRgn(Canvas.Handle, Region) = 0, 'no clipping');
  DeleteObject(Region);
end;

procedure TestText;
var
  Size: TSize;
  Metrics: TTextMetric;
  Fit: Integer;
  Widths, Advances: array[0..4] of Integer;
  R: TRect;
begin
  Canvas.Font.Height := -20;
  Canvas.Brush.Style := bsClear;
  GetTextExtentPoint32W(Canvas.Handle, '가나abc', 5, Size);
  Check(Size.cx = 50, 'width');
  GetTextMetrics(Canvas.Handle, Metrics);
  Check(Metrics.tmHeight = Size.cy, 'height');
  Check(Metrics.tmAscent + Metrics.tmDescent = Metrics.tmHeight, 'ascent');
  GetTextExtentExPointW(Canvas.Handle, '가나abc', 5, 35, @Fit, @Widths[0], Size);
  Check(Fit = 3, 'characters that fit');
  Check((Widths[0] = 10) and (Widths[4] = 50), 'widths');
  GetTextExtentExPointW(Canvas.Handle, #$D83D#$DE00#$D83D#$DE00, 4, 35, @Fit, nil, Size);
  Check(Fit = 2, 'half of a character');
  SetTextAlign(Canvas.Handle, TA_BASELINE);
  Log.Log.Clear;
  TextOutW(Canvas.Handle, 10, 50, '가나', 2);
  CheckLog('textat 10 50 20 "가나";', 'baseline');
  SetTextAlign(Canvas.Handle, TA_RIGHT or TA_BASELINE);
  TextOutW(Canvas.Handle, 100, 50, 'ab', 2);
  CheckLog('textat 80 50 20 "ab";', 'right');
  SetTextAlign(Canvas.Handle, TA_LEFT or TA_BASELINE);
  Advances[0] := 10;
  Advances[1] := 30;
  Advances[2] := 10;
  ExtTextOutW(Canvas.Handle, 0, 50, 0, nil, 'a b', 3, @Advances[0]);
  CheckLog('textat 0 50 20 "a "; textat 40 50 20 "b";', 'advances');
  R := Rect(0, 0, 10, 10);
  ExtTextOutW(Canvas.Handle, 0, 9, ETO_CLIPPED, @R, 'a', 1, nil);
  CheckLog('save; clip 0,0,10,10; textat 0 9 20 "a"; restore;', 'clipped');
  R := Rect(0, 0, 100, 100);
  DrawText(Canvas.Handle, '가', -1, R, DT_CALCRECT);
  Check(R.Right = 10, 'calculated rectangle');
  ReleaseCanvas(Canvas);
end;

procedure TestScreen;
var
  Form: TForm;
  Panel: TCustomControl;
  P: TPoint;
begin
  Form := TForm.CreateNew(nil);
  Form.SetBounds(100, 100, 300, 200);
  Panel := TCustomControl.Create(Form);
  Panel.Parent := Form;
  Panel.SetBounds(50, 50, 100, 100);
  Form.Show;
  Headless.Cursor := Panel.ClientToScreen(Point(5, 5));
  Check(GetCursorPos(P) and (P = Headless.Cursor), 'cursor');
  Check(WindowFromPoint(P) = Panel.Handle, 'control under the mouse');
  Check(WindowFromPoint(Form.ClientToScreen(Point(5, 5))) = Form.Handle, 'form under the mouse');
  Check(WindowFromPoint(Point(5000, 5000)) = 0, 'no window');
  Form.Free;
  Check(MulDiv(10, 3, 4) = 8, 'MulDiv');
  Check(MulDiv(1, 1, 0) = -1, 'MulDiv by zero');
  Check((LoWord($12345678) = $5678) and (HiWord($12345678) = $1234), 'words');
end;

begin
  Application.Initialize;
  Log := TRecordingContext.Create;
  Canvas := TCanvas.Create;
  Canvas.Context := Log;
  TestRegions;
  TestClipping;
  TestText;
  TestScreen;
  WriteLn(Checks, ' checks, ', Failed, ' failed');
  if Failed > 0 then
    Halt(1);
end.
