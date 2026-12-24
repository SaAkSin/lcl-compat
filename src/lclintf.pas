{ Functions of Windows that components from Lazarus draw with, on top of the canvas of the VCL.

  A device context (HDC) belongs to a TCanvas and has what the canvas of the VCL does not: a
  clipping region, an origin, and how text is aligned. Regions are lists of rectangles.

  This is new code, not taken from Lazarus. }
unit LCLIntf;

{$mode delphi}{$H+}

interface

uses
  Types, SysUtils, Classes, Math, Vcl.Backend, Vcl.Graphics, Vcl.Controls, LCLType;

type
  TCanvasCompat = class helper for TCanvas
  private
    function GetHandle: HDC;
  public
    { The device context of this canvas. It is made when it is needed first. }
    property Handle: HDC read GetHandle;
  end;

  TControlCompat = class helper for TWinControl
  private
    function GetHandle: HWND;
  public
    property Handle: HWND read GetHandle;
  end;

{ Gives back what the canvas was drawn with: the clipping, the origin and the way of text. A
  control calls it at the end of its Paint, and before it frees a canvas of its own. }
procedure ReleaseCanvas(Canvas: TCanvas);

{ GetDC(0) and CreateCompatibleDC give a context to measure text with, whose font is that of
  SelectFont. }
function GetDC(Wnd: HWND): HDC;
function ReleaseDC(Wnd: HWND; DC: HDC): Integer;
procedure SelectFont(DC: HDC; Font: TFont);
function GetDeviceCaps(DC: HDC; Index: Integer): Integer;
function GetSystemMetrics(Index: Integer): Integer;

{ Clipping. A region of several rectangles clips to the rectangle around them. }
function CreateRectRgn(X1, Y1, X2, Y2: Integer): HRGN;
function CreateRectRgnIndirect(const R: TRect): HRGN;
function CreateEllipticRgnIndirect(const R: TRect): HRGN;
function CreatePolygonRgn(const Points: array of TPoint; Count, FillMode: Integer): HRGN; overload;
function CreatePolygonRgn(Points: PPoint; Count, FillMode: Integer): HRGN; overload;
function CombineRgn(Dest, Src1, Src2: HRGN; Mode: Integer): Integer;
function PtInRegion(Rgn: HRGN; X, Y: Integer): Boolean;
function GetRgnBox(Rgn: HRGN; out R: TRect): Integer;
function SelectClipRgn(DC: HDC; Rgn: HRGN): Integer;
function GetClipRgn(DC: HDC; Rgn: HRGN): Integer;
function GetClipBox(DC: HDC; out R: TRect): Integer;
function IntersectClipRect(DC: HDC; X1, Y1, X2, Y2: Integer): Integer;
function DeleteObject(Obj: HGDIOBJ): Boolean;

{ The point of a drawing that is at the top left of the canvas }
function SetWindowOrgEx(DC: HDC; X, Y: Integer; Old: PPoint): Boolean;
function GetWindowOrgEx(DC: HDC; out P: TPoint): Integer;
function MoveWindowOrg(DC: HDC; DX, DY: Integer): Boolean;

{ Text }
function SetTextAlign(DC: HDC; Mode: UINT): UINT;
function SetBkMode(DC: HDC; Mode: Integer): Integer;
function SetTextCharacterExtra(DC: HDC; Extra: Integer): Integer;
function SetTextJustification(DC: HDC; Extra, Count: Integer): Boolean;
function GetTextMetrics(DC: HDC; out Metrics: TTextMetric): Boolean;
function GetTextExtentPoint32W(DC: HDC; Text: PWideChar; Count: Integer; out Size: TSize): Boolean;
{ Fit gets the number of characters that are not wider than MaxWidth together, and Widths, if
  it is there, the width of the text up to each character. }
function GetTextExtentExPointW(DC: HDC; Text: PWideChar; Count, MaxWidth: Integer;
  Fit, Widths: PInteger; out Size: TSize): Boolean;
{ Advances, if it is there, has the distance from each character to the next one. }
function ExtTextOutW(DC: HDC; X, Y: Integer; Options: UINT; R: PRect; Text: PWideChar;
  Count: Integer; Advances: PInteger): Boolean;
function TextOutW(DC: HDC; X, Y: Integer; Text: PWideChar; Count: Integer): Boolean;
function DrawTextW(DC: HDC; Text: PWideChar; Count: Integer; var R: TRect; Flags: UINT): Integer;
function DrawText(DC: HDC; Text: PChar; Count: Integer; var R: TRect; Flags: UINT): Integer;

{ The mouse, the keyboard and the screen }
function GetCursorPos(var P: TPoint): Boolean;
{ The control under a point of the screen, if it belongs to this program }
function WindowFromPoint(P: TPoint): HWND;
function InvalidateRect(Wnd: HWND; R: PRect; Erase: Boolean): Boolean;
function MulDiv(Number, Numerator, Denominator: Integer): Integer;
function GetTickCount: LongWord;
function GetTickCount64: QWord;

function LoWord(Value: LongInt): Word;
function HiWord(Value: LongInt): Word;

function RGB(R, G, B: Byte): TColor;
function GetRValue(Color: TColor): Byte;
function GetGValue(Color: TColor): Byte;
function GetBValue(Color: TColor): Byte;

{ Opens a page or a file with the program that the system has for it }
function OpenURL(const Url: string): Boolean;
function OpenDocument(const Path: string): Boolean;

implementation

uses
  Vcl.Forms, Process;

type
  TRegion = class
  public
    Rects: array of TRect;
    { The outline, when this is one polygon }
    Points: array of TPoint;
    function Bounds: TRect;
    procedure Assign(Source: TRegion);
    procedure SetRect(const R: TRect);
    function Contains(X, Y: Integer): Boolean;
  end;

  TDeviceContext = class
  public
    Canvas: TCanvas;
    OwnsCanvas: Boolean;
    { Where the clipping was set. It is lost when the canvas gets another one. }
    Context: TGraphicsContext;
    Clipped: Boolean;
    Clip: TRegion;
    Origin: TPoint;
    Align: UINT;
    BkMode: Integer;
    CharExtra, JustifyExtra, JustifyCount: Integer;
    constructor Create(ACanvas: TCanvas);
    destructor Destroy; override;
    procedure Reset;
    { Begins to clip and move again after a change }
    procedure Update;
    procedure Check;
    function Width(const Text: UnicodeString): Integer;
    procedure DrawRun(X, Y: Integer; const Text: UnicodeString);
  end;

  TAscent = class
    Value, Height: Integer;
  end;

var
  Contexts: TFPList;
  LastContext: TDeviceContext;
  Ascents: TStringList;

{ TRegion }

function TRegion.Bounds: TRect;
var
  I: Integer;
begin
  Result := Rect(0, 0, 0, 0);
  for I := 0 to High(Rects) do
    if I = 0 then
      Result := Rects[0]
    else
      Result := Rect(Min(Result.Left, Rects[I].Left), Min(Result.Top, Rects[I].Top),
        Max(Result.Right, Rects[I].Right), Max(Result.Bottom, Rects[I].Bottom));
end;

procedure TRegion.Assign(Source: TRegion);
begin
  Rects := Copy(Source.Rects);
  Points := Copy(Source.Points);
end;

procedure TRegion.SetRect(const R: TRect);
begin
  Points := nil;
  if (R.Left < R.Right) and (R.Top < R.Bottom) then
  begin
    SetLength(Rects, 1);
    Rects[0] := R;
  end
  else
    Rects := nil;
end;

function TRegion.Contains(X, Y: Integer): Boolean;
var
  I, J: Integer;
begin
  Result := False;
  if Points <> nil then
  begin
    J := High(Points);
    for I := 0 to High(Points) do
    begin
      if ((Points[I].Y > Y) <> (Points[J].Y > Y)) and (X < (Points[J].X - Points[I].X) *
        (Y - Points[I].Y) / (Points[J].Y - Points[I].Y) + Points[I].X) then
        Result := not Result;
      J := I;
    end;
    Exit;
  end;
  for I := 0 to High(Rects) do
    if PtInRect(Rects[I], Point(X, Y)) then
      Exit(True);
end;

{ TDeviceContext }

constructor TDeviceContext.Create(ACanvas: TCanvas);
begin
  Canvas := ACanvas;
  Clip := TRegion.Create;
  Reset;
end;

destructor TDeviceContext.Destroy;
begin
  Clip.Free;
  if OwnsCanvas then
    Canvas.Free;
  inherited;
end;

procedure TDeviceContext.Reset;
begin
  if (Context <> nil) and (Canvas.Context = Context) then
    Context.RestoreState;
  Context := nil;
  Clipped := False;
  Origin := Point(0, 0);
  Align := TA_LEFT or TA_TOP;
  BkMode := OPAQUE;
  CharExtra := 0;
  JustifyExtra := 0;
  JustifyCount := 0;
end;

{ The canvas of a control has another context for each paint, and with it the clipping of the
  one before is gone. }
procedure TDeviceContext.Check;
begin
  if (Context <> nil) and (Canvas.Context <> Context) then
  begin
    Context := nil;
    Reset;
  end;
end;

procedure TDeviceContext.Update;
begin
  if Context <> nil then
  begin
    Context.RestoreState;
    Context := nil;
  end;
  if not Clipped and (Origin.X = 0) and (Origin.Y = 0) then Exit;
  Context := Canvas.Context;
  if Context = nil then Exit;
  Context.SaveState;
  { A region has the coordinates of the canvas, whatever the origin is. }
  if Clipped then
    Context.ClipRect(Clip.Bounds);
  Context.Translate(-Origin.X, -Origin.Y);
end;

function TDeviceContext.Width(const Text: UnicodeString): Integer;
begin
  if Text = '' then Exit(0);
  Result := Canvas.TextWidth(UTF8Encode(Text)) + Length(Text) * CharExtra;
end;

{ Where the letters stand, from the top of a line. The VCL does not tell, so a letter is drawn
  and looked at. }
function AscentOf(Font: TFont): TAscent;
var
  Name: string;
  I, X, Y: Integer;
  Bitmap: TBitmap;
  Line: PByte;
begin
  Name := Format('%s|%d|%d', [Font.Name, Font.Height, Byte(fsBold in Font.Style) +
    2 * Byte(fsItalic in Font.Style)]);
  I := Ascents.IndexOf(Name);
  if I >= 0 then Exit(TAscent(Ascents.Objects[I]));
  Result := TAscent.Create;
  Bitmap := TBitmap.Create;
  try
    Bitmap.PixelFormat := pf24bit;
    Bitmap.Canvas.Font.Assign(Font);
    Bitmap.Canvas.Font.Color := clBlack;
    Bitmap.Canvas.Font.Style := Font.Style - [fsUnderline, fsStrikeOut];
    Result.Height := Max(1, Bitmap.Canvas.TextHeight('H'));
    Bitmap.SetSize(Max(1, Bitmap.Canvas.TextWidth('H')), Result.Height);
    Bitmap.Canvas.Brush.Style := bsClear;
    Bitmap.Canvas.TextOut(0, 0, 'H');
    for Y := Bitmap.Height - 1 downto 0 do
    begin
      Line := Bitmap.ScanLine[Y];
      for X := 0 to 3 * Bitmap.Width - 1 do
        if Line[X] < 128 then
        begin
          Result.Value := Y + 1;
          Break;
        end;
      if Result.Value > 0 then Break;
    end;
  finally
    Bitmap.Free;
  end;
  { Without a screen there is nothing to see. }
  if Result.Value = 0 then
    Result.Value := Round(Result.Height * 0.8);
  Ascents.AddObject(Name, Result);
end;

procedure TDeviceContext.DrawRun(X, Y: Integer; const Text: UnicodeString);
var
  S: string;
  I, Top, Height, W: Integer;
  Ascent: TAscent;
begin
  if Text = '' then Exit;
  S := UTF8Encode(Text);
  Ascent := AscentOf(Canvas.Font);
  Height := Ascent.Height;
  Top := Y;
  if Align and TA_BASELINE = TA_BASELINE then
    Dec(Top, Ascent.Value)
  else if Align and TA_BOTTOM <> 0 then
    Dec(Top, Height);
  W := Width(Text);
  if (BkMode = OPAQUE) and (Canvas.Brush.Style <> bsClear) then
    Canvas.FillRect(Rect(X, Top, X + W, Top + Height));
  if Canvas.Context = nil then Exit;
  if CharExtra = 0 then
    Canvas.Context.DrawTextAt(X, Top + Ascent.Value, S, Canvas.Font.Spec, Abs(Canvas.Font.Height))
  else
    for I := 1 to Length(Text) do
      Canvas.Context.DrawTextAt(X + Width(Copy(Text, 1, I - 1)), Top + Ascent.Value,
        UTF8Encode(Text[I]), Canvas.Font.Spec, Abs(Canvas.Font.Height));
end;

function ContextOf(Canvas: TCanvas): TDeviceContext;
var
  I: Integer;
begin
  Result := LastContext;
  if (Result = nil) or (Result.Canvas <> Canvas) then
  begin
    Result := nil;
    for I := 0 to Contexts.Count - 1 do
      if TDeviceContext(Contexts[I]).Canvas = Canvas then
      begin
        Result := TDeviceContext(Contexts[I]);
        Break;
      end;
    if Result = nil then
    begin
      Result := TDeviceContext.Create(Canvas);
      Contexts.Add(Result);
    end;
    LastContext := Result;
  end;
  Result.Check;
end;

function DeviceContext(DC: HDC): TDeviceContext;
begin
  Result := TDeviceContext(DC);
  if Result <> nil then
    Result.Check;
end;

function TCanvasCompat.GetHandle: HDC;
begin
  Result := HDC(ContextOf(Self));
end;

function TControlCompat.GetHandle: HWND;
begin
  Result := HWND(Self);
end;

procedure ReleaseCanvas(Canvas: TCanvas);
var
  I: Integer;
  DC: TDeviceContext;
begin
  for I := Contexts.Count - 1 downto 0 do
  begin
    DC := TDeviceContext(Contexts[I]);
    if DC.Canvas <> Canvas then Continue;
    DC.Reset;
    Contexts.Delete(I);
    if LastContext = DC then
      LastContext := nil;
    DC.Free;
  end;
end;

function GetDC(Wnd: HWND): HDC;
var
  DC: TDeviceContext;
begin
  DC := TDeviceContext.Create(TCanvas.Create);
  DC.OwnsCanvas := True;
  Result := HDC(DC);
end;

function ReleaseDC(Wnd: HWND; DC: HDC): Integer;
begin
  TDeviceContext(DC).Free;
  Result := 1;
end;

procedure SelectFont(DC: HDC; Font: TFont);
begin
  DeviceContext(DC).Canvas.Font := Font;
end;

function GetDeviceCaps(DC: HDC; Index: Integer): Integer;
begin
  case Index of
    LOGPIXELSX, LOGPIXELSY: Result := Screen.PixelsPerInch;
    BITSPIXEL: Result := 32;
    PLANES: Result := 1;
    NUMCOLORS: Result := -1;
    HORZRES, PHYSICALWIDTH: Result := Screen.Width;
    VERTRES, PHYSICALHEIGHT: Result := Screen.Height;
  else
    Result := 0;
  end;
end;

function GetSystemMetrics(Index: Integer): Integer;
begin
  case Index of
    SM_CXSCREEN: Result := Screen.Width;
    SM_CYSCREEN: Result := Screen.Height;
    SM_CXVSCROLL, SM_CYHSCROLL: Result := Backend.ScrollBarSize;
  else
    Result := 0;
  end;
end;

{ Regions }

function CreateRectRgn(X1, Y1, X2, Y2: Integer): HRGN;
var
  Region: TRegion;
begin
  Region := TRegion.Create;
  Region.SetRect(Rect(Min(X1, X2), Min(Y1, Y2), Max(X1, X2), Max(Y1, Y2)));
  Result := HRGN(Region);
end;

function CreateRectRgnIndirect(const R: TRect): HRGN;
begin
  Result := CreateRectRgn(R.Left, R.Top, R.Right, R.Bottom);
end;

function CreatePolygonRgn(Points: PPoint; Count, FillMode: Integer): HRGN;
var
  Region: TRegion;
  I: Integer;
  R: TRect;
begin
  Region := TRegion.Create;
  if Count > 0 then
  begin
    R := Rect(Points^.X, Points^.Y, Points^.X, Points^.Y);
    for I := 0 to Count - 1 do
      with Points[I] do
        R := Rect(Min(R.Left, X), Min(R.Top, Y), Max(R.Right, X), Max(R.Bottom, Y));
    Region.SetRect(R);
    SetLength(Region.Points, Count);
    Move(Points^, Region.Points[0], Count * SizeOf(TPoint));
  end;
  Result := HRGN(Region);
end;

function CreatePolygonRgn(const Points: array of TPoint; Count, FillMode: Integer): HRGN;
begin
  Result := CreatePolygonRgn(PPoint(@Points[0]), Count, FillMode);
end;

function CreateEllipticRgnIndirect(const R: TRect): HRGN;
var
  Points: array[0..47] of TPoint;
  I: Integer;
begin
  for I := 0 to High(Points) do
    Points[I] := Point(Round((R.Left + R.Right + (R.Right - R.Left) * Cos(I * Pi / 24)) / 2),
      Round((R.Top + R.Bottom + (R.Bottom - R.Top) * Sin(I * Pi / 24)) / 2));
  Result := CreatePolygonRgn(Points, Length(Points), WINDING);
end;

function RegionKind(Region: TRegion): Integer;
begin
  case Length(Region.Rects) of
    0: Result := NULLREGION;
    1: Result := SIMPLEREGION;
  else
    Result := COMPLEXREGION;
  end;
end;

function CombineRgn(Dest, Src1, Src2: HRGN; Mode: Integer): Integer;
var
  A, B, New: TRegion;
  Left: array of TRect;
  I, J: Integer;

  procedure Add(X1, Y1, X2, Y2: Integer);
  begin
    if (X1 >= X2) or (Y1 >= Y2) then Exit;
    SetLength(New.Rects, Length(New.Rects) + 1);
    New.Rects[High(New.Rects)] := Rect(X1, Y1, X2, Y2);
  end;

  { What is left of Left without R }
  procedure Subtract(const R: TRect);
  var
    K: Integer;
    C: TRect;
  begin
    New.Rects := nil;
    for K := 0 to High(Left) do
      if IntersectRect(C, Left[K], R) then
      begin
        Add(Left[K].Left, Left[K].Top, Left[K].Right, C.Top);
        Add(Left[K].Left, C.Top, C.Left, C.Bottom);
        Add(C.Right, C.Top, Left[K].Right, C.Bottom);
        Add(Left[K].Left, C.Bottom, Left[K].Right, Left[K].Bottom);
      end
      else
        Add(Left[K].Left, Left[K].Top, Left[K].Right, Left[K].Bottom);
    Left := New.Rects;
  end;

begin
  A := TRegion(Src1);
  B := TRegion(Src2);
  New := TRegion.Create;
  try
    case Mode of
      RGN_COPY: New.Assign(A);
      RGN_AND:
        for I := 0 to High(A.Rects) do
          for J := 0 to High(B.Rects) do
            Add(Max(A.Rects[I].Left, B.Rects[J].Left), Max(A.Rects[I].Top, B.Rects[J].Top),
              Min(A.Rects[I].Right, B.Rects[J].Right), Min(A.Rects[I].Bottom, B.Rects[J].Bottom));
      RGN_OR:
        begin
          for I := 0 to High(A.Rects) do
            Add(A.Rects[I].Left, A.Rects[I].Top, A.Rects[I].Right, A.Rects[I].Bottom);
          for I := 0 to High(B.Rects) do
            Add(B.Rects[I].Left, B.Rects[I].Top, B.Rects[I].Right, B.Rects[I].Bottom);
        end;
      RGN_DIFF:
        begin
          Left := Copy(A.Rects);
          for I := 0 to High(B.Rects) do
            Subtract(B.Rects[I]);
          New.Rects := Left;
        end;
    else
      Exit(ERROR);
    end;
    TRegion(Dest).Assign(New);
    Result := RegionKind(New);
  finally
    New.Free;
  end;
end;

function PtInRegion(Rgn: HRGN; X, Y: Integer): Boolean;
begin
  Result := TRegion(Rgn).Contains(X, Y);
end;

function GetRgnBox(Rgn: HRGN; out R: TRect): Integer;
begin
  R := TRegion(Rgn).Bounds;
  Result := RegionKind(TRegion(Rgn));
end;

function SelectClipRgn(DC: HDC; Rgn: HRGN): Integer;
begin
  Result := NULLREGION;
  with DeviceContext(DC) do
  begin
    Clipped := Rgn <> 0;
    if Clipped then
    begin
      Clip.Assign(TRegion(Rgn));
      Result := RegionKind(Clip);
    end;
    Update;
  end;
end;

function GetClipRgn(DC: HDC; Rgn: HRGN): Integer;
begin
  with DeviceContext(DC) do
  begin
    if Clipped then
      TRegion(Rgn).Assign(Clip);
    Result := Ord(Clipped);
  end;
end;

function GetClipBox(DC: HDC; out R: TRect): Integer;
begin
  R := Rect(0, 0, MaxInt div 2, MaxInt div 2);
  Result := SIMPLEREGION;
  with DeviceContext(DC) do
    if Clipped then
    begin
      R := Clip.Bounds;
      OffsetRect(R, Origin.X, Origin.Y);
      Result := RegionKind(Clip);
    end;
end;

function IntersectClipRect(DC: HDC; X1, Y1, X2, Y2: Integer): Integer;
var
  R, C: TRect;
begin
  with DeviceContext(DC) do
  begin
    R := Rect(X1 - Origin.X, Y1 - Origin.Y, X2 - Origin.X, Y2 - Origin.Y);
    if Clipped then
    begin
      if not IntersectRect(C, Clip.Bounds, R) then
        C := Rect(0, 0, 0, 0);
      R := C;
    end;
    Clip.SetRect(R);
    Clipped := True;
    Update;
    Result := RegionKind(Clip);
  end;
end;

function DeleteObject(Obj: HGDIOBJ): Boolean;
begin
  { Regions are the only objects that are made here. }
  TRegion(Obj).Free;
  Result := Obj <> 0;
end;

{ Origin }

function SetWindowOrgEx(DC: HDC; X, Y: Integer; Old: PPoint): Boolean;
begin
  with DeviceContext(DC) do
  begin
    if Old <> nil then
      Old^ := Origin;
    Origin := Point(X, Y);
    Update;
  end;
  Result := True;
end;

function GetWindowOrgEx(DC: HDC; out P: TPoint): Integer;
begin
  P := DeviceContext(DC).Origin;
  Result := 1;
end;

function MoveWindowOrg(DC: HDC; DX, DY: Integer): Boolean;
var
  P: TPoint;
begin
  GetWindowOrgEx(DC, P);
  Result := SetWindowOrgEx(DC, P.X - DX, P.Y - DY, nil);
end;

{ Text }

function SetTextAlign(DC: HDC; Mode: UINT): UINT;
begin
  with DeviceContext(DC) do
  begin
    Result := Align;
    Align := Mode;
  end;
end;

function SetBkMode(DC: HDC; Mode: Integer): Integer;
begin
  with DeviceContext(DC) do
  begin
    Result := BkMode;
    BkMode := Mode;
  end;
end;

function SetTextCharacterExtra(DC: HDC; Extra: Integer): Integer;
begin
  with DeviceContext(DC) do
  begin
    Result := CharExtra;
    CharExtra := Extra;
  end;
end;

function SetTextJustification(DC: HDC; Extra, Count: Integer): Boolean;
begin
  with DeviceContext(DC) do
  begin
    JustifyExtra := Extra;
    JustifyCount := Count;
  end;
  Result := True;
end;

function GetTextMetrics(DC: HDC; out Metrics: TTextMetric): Boolean;
var
  Ascent: TAscent;
  Canvas: TCanvas;
begin
  Canvas := DeviceContext(DC).Canvas;
  Ascent := AscentOf(Canvas.Font);
  Metrics := Default(TTextMetric);
  Metrics.tmHeight := Ascent.Height;
  Metrics.tmAscent := Ascent.Value;
  Metrics.tmDescent := Ascent.Height - Ascent.Value;
  Metrics.tmInternalLeading := Max(0, Ascent.Height - Abs(Canvas.Font.Height));
  Metrics.tmAveCharWidth := Canvas.TextWidth('x');
  Metrics.tmMaxCharWidth := Canvas.TextWidth('W');
  Metrics.tmWeight := 400;
  if fsBold in Canvas.Font.Style then
    Metrics.tmWeight := 700;
  Metrics.tmItalic := Ord(fsItalic in Canvas.Font.Style);
  Metrics.tmUnderlined := Ord(fsUnderline in Canvas.Font.Style);
  Metrics.tmStruckOut := Ord(fsStrikeOut in Canvas.Font.Style);
  Result := True;
end;

function TextOf(Text: PWideChar; Count: Integer): UnicodeString;
begin
  if Count < 0 then
    Result := Text
  else
    SetString(Result, Text, Count);
end;

function GetTextExtentPoint32W(DC: HDC; Text: PWideChar; Count: Integer; out Size: TSize): Boolean;
begin
  with DeviceContext(DC) do
  begin
    Size.cx := Width(TextOf(Text, Count));
    Size.cy := AscentOf(Canvas.Font).Height;
  end;
  Result := True;
end;

function GetTextExtentExPointW(DC: HDC; Text: PWideChar; Count, MaxWidth: Integer;
  Fit, Widths: PInteger; out Size: TSize): Boolean;
var
  Context: TDeviceContext;
  S: UnicodeString;
  Low, High, Middle, I: Integer;
begin
  Context := DeviceContext(DC);
  Result := GetTextExtentPoint32W(DC, Text, Count, Size);
  S := TextOf(Text, Count);
  if Widths <> nil then
    for I := 1 to Length(S) do
      Widths[I - 1] := Context.Width(Copy(S, 1, I));
  if Fit = nil then Exit;
  if Size.cx <= MaxWidth then
  begin
    Fit^ := Length(S);
    Exit;
  end;
  Low := 0;
  High := Length(S);
  while High - Low > 1 do
  begin
    Middle := (Low + High) div 2;
    if Context.Width(Copy(S, 1, Middle)) <= MaxWidth then
      Low := Middle
    else
      High := Middle;
  end;
  { The two halves of a character outside of the basic plane stay together. }
  if (Low > 0) and (S[Low] >= #$D800) and (S[Low] <= #$DBFF) then
    Dec(Low);
  Fit^ := Low;
end;

function ExtTextOutW(DC: HDC; X, Y: Integer; Options: UINT; R: PRect; Text: PWideChar;
  Count: Integer; Advances: PInteger): Boolean;
var
  Context: TDeviceContext;
  S: UnicodeString;
  I, First, At, Extra, Spaces, Total: Integer;
begin
  Result := True;
  Context := DeviceContext(DC);
  S := TextOf(Text, Count);
  with Context do
  begin
    if Canvas.Context = nil then Exit;
    if Align and TA_CENTER = TA_CENTER then
      Dec(X, Width(S) div 2)
    else if Align and TA_RIGHT <> 0 then
      Dec(X, Width(S));
    if Options and ETO_CLIPPED <> 0 then
    begin
      Canvas.Context.SaveState;
      Canvas.Context.ClipRect(R^);
    end;
    try
      if Options and ETO_OPAQUE <> 0 then
        Canvas.FillRect(R^);
      if (Advances = nil) and (JustifyCount = 0) then
      begin
        DrawRun(X, Y, S);
        Exit;
      end;
      { Only spaces get wider, so that the words look as they always do. }
      First := 1;
      At := X;
      Total := 0;
      Spaces := 0;
      for I := 1 to Length(S) do
      begin
        if Advances <> nil then
          Inc(Total, Advances[I - 1]);
        if (S[I] <> ' ') and (S[I] <> #160) and (I < Length(S)) then Continue;
        DrawRun(At, Y, Copy(S, First, I - First + 1));
        if Advances <> nil then
          At := X + Total
        else
        begin
          Inc(Spaces);
          Extra := MulDiv(JustifyExtra, Min(Spaces, JustifyCount), JustifyCount);
          At := X + Width(Copy(S, 1, I)) + Extra;
        end;
        First := I + 1;
      end;
    finally
      if Options and ETO_CLIPPED <> 0 then
        Canvas.Context.RestoreState;
    end;
  end;
end;

function TextOutW(DC: HDC; X, Y: Integer; Text: PWideChar; Count: Integer): Boolean;
begin
  Result := ExtTextOutW(DC, X, Y, 0, nil, Text, Count, nil);
end;

function DrawText(DC: HDC; Text: PChar; Count: Integer; var R: TRect; Flags: UINT): Integer;
var
  S: string;
  Format: TTextFormat;
  Style: TBrushStyle;
  Box: TRect;
begin
  if Count < 0 then
    S := Text
  else
    SetString(S, Text, Count);
  Format := [];
  if Flags and DT_CENTER <> 0 then Include(Format, tfCenter);
  if Flags and DT_RIGHT <> 0 then Include(Format, tfRight);
  if Flags and DT_VCENTER <> 0 then Include(Format, tfVerticalCenter);
  if Flags and DT_BOTTOM <> 0 then Include(Format, tfBottom);
  if Flags and DT_WORDBREAK <> 0 then Include(Format, tfWordBreak);
  if Flags and DT_SINGLELINE <> 0 then Include(Format, tfSingleLine);
  if Flags and DT_NOCLIP <> 0 then Include(Format, tfNoClip);
  if Flags and DT_NOPREFIX <> 0 then Include(Format, tfNoPrefix);
  if Flags and DT_END_ELLIPSIS <> 0 then Include(Format, tfEndEllipsis);
  with DeviceContext(DC) do
  begin
    Box := R;
    Canvas.TextRect(Box, S, Format + [tfCalcRect]);
    Result := Box.Bottom - Box.Top;
    if Flags and DT_CALCRECT <> 0 then
    begin
      R := Box;
      Exit;
    end;
    Style := Canvas.Brush.Style;
    if BkMode = TRANSPARENT then
      Canvas.Brush.Style := bsClear;
    Box := R;
    Canvas.TextRect(Box, S, Format);
    Canvas.Brush.Style := Style;
  end;
end;

function DrawTextW(DC: HDC; Text: PWideChar; Count: Integer; var R: TRect; Flags: UINT): Integer;
var
  S: string;
begin
  S := UTF8Encode(TextOf(Text, Count));
  Result := DrawText(DC, PChar(S), Length(S), R, Flags);
end;

{ The mouse and the screen }

function GetCursorPos(var P: TPoint): Boolean;
begin
  P := Backend.CursorPos;
  Result := True;
end;

function WindowFromPoint(P: TPoint): HWND;
var
  Control, Inner: TWinControl;
  At: TPoint;
  I: Integer;
begin
  Inner := Screen.WindowAt(P);
  repeat
    Control := Inner;
    Inner := nil;
    if Control = nil then Break;
    At := Control.ScreenToClient(P);
    { The last one is in front. }
    for I := Control.ControlCount - 1 downto 0 do
      if (Control.Controls[I] is TWinControl) and Control.Controls[I].Visible and
        PtInRect(Control.Controls[I].BoundsRect, At) then
      begin
        Inner := TWinControl(Control.Controls[I]);
        Break;
      end;
  until Inner = nil;
  Result := HWND(Control);
end;

function InvalidateRect(Wnd: HWND; R: PRect; Erase: Boolean): Boolean;
begin
  TWinControl(Wnd).Invalidate;
  Result := True;
end;

function MulDiv(Number, Numerator, Denominator: Integer): Integer;
begin
  if Denominator = 0 then
    Result := -1
  else
    Result := Round(Int64(Number) * Numerator / Denominator);
end;

function GetTickCount: LongWord;
begin
  Result := LongWord(SysUtils.GetTickCount64);
end;

function GetTickCount64: QWord;
begin
  Result := SysUtils.GetTickCount64;
end;

function LoWord(Value: LongInt): Word;
begin
  Result := Value and $FFFF;
end;

function HiWord(Value: LongInt): Word;
begin
  Result := (Value shr 16) and $FFFF;
end;

function RGB(R, G, B: Byte): TColor;
begin
  Result := Vcl.Graphics.RGB(R, G, B);
end;

function GetRValue(Color: TColor): Byte;
begin
  Result := Byte(Color);
end;

function GetGValue(Color: TColor): Byte;
begin
  Result := Byte(Color shr 8);
end;

function GetBValue(Color: TColor): Byte;
begin
  Result := Byte(Color shr 16);
end;

function OpenURL(const Url: string): Boolean;
var
  Output: string;
begin
  { A name that begins with a dash would be an option. }
  if (Url = '') or (Url[1] = '-') then Exit(False);
  {$ifdef DARWIN}
  Result := RunCommand('/usr/bin/open', [Url], Output);
  {$else}
  Result := RunCommand('xdg-open', [Url], Output);
  {$endif}
end;

function OpenDocument(const Path: string): Boolean;
begin
  Result := OpenURL(ExpandFileName(Path));
end;

procedure FreeAll;
var
  I: Integer;
begin
  LastContext := nil;
  for I := 0 to Contexts.Count - 1 do
    TDeviceContext(Contexts[I]).Free;
  Contexts.Free;
  for I := 0 to Ascents.Count - 1 do
    Ascents.Objects[I].Free;
  Ascents.Free;
end;

initialization
  Contexts := TFPList.Create;
  Ascents := TStringList.Create;
  Ascents.Sorted := True;

finalization
  FreeAll;
end.
