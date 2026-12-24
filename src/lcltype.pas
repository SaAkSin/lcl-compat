{ The types and constants of Windows that components from Lazarus expect in LCLType, on top of
  the VCL of Arti Studio. Nothing here is a type of its own where the VCL has one.

  This is new code, not taken from Lazarus. }
unit LCLType;

{$mode delphi}{$H+}

interface

uses
  Types, SysUtils, System.UITypes, Vcl.Graphics, Vcl.Controls;

type
  { A handle is the address of an object of LCLIntf, or of a control. }
  THandle = PtrUInt;
  HDC = PtrUInt;
  HWND = PtrUInt;
  HGDIOBJ = PtrUInt;
  HRGN = HGDIOBJ;
  HFONT = HGDIOBJ;
  HPEN = HGDIOBJ;
  HBRUSH = HGDIOBJ;
  HBITMAP = HGDIOBJ;
  HPALETTE = HGDIOBJ;
  HICON = HGDIOBJ;
  HCURSOR = HGDIOBJ;
  WPARAM = PtrUInt;
  LPARAM = PtrInt;
  LRESULT = PtrInt;
  UINT = LongWord;
  BOOL = LongBool;
  PBOOL = ^BOOL;
  COLORREF = TColor;
  TColorRef = COLORREF;
  PSize = Types.PSize;
  PPoint = Types.PPoint;
  PRect = Types.PRect;

  TTextMetric = record
    tmHeight, tmAscent, tmDescent, tmInternalLeading, tmExternalLeading: Integer;
    tmAveCharWidth, tmMaxCharWidth, tmWeight, tmOverhang: Integer;
    tmItalic, tmUnderlined, tmStruckOut, tmPitchAndFamily, tmCharSet: Byte;
  end;
  TTextMetrics = TTextMetric;
  PTextMetric = ^TTextMetric;

const
  { SetBkMode }
  TRANSPARENT = 1;
  OPAQUE = 2;

  { SetTextAlign }
  TA_NOUPDATECP = 0;
  TA_UPDATECP = 1;
  TA_LEFT = 0;
  TA_RIGHT = 2;
  TA_CENTER = 6;
  TA_TOP = 0;
  TA_BOTTOM = 8;
  TA_BASELINE = 24;

  { ExtTextOut }
  ETO_OPAQUE = 2;
  ETO_CLIPPED = 4;

  { DrawText }
  DT_TOP = 0;
  DT_LEFT = 0;
  DT_CENTER = 1;
  DT_RIGHT = 2;
  DT_VCENTER = 4;
  DT_BOTTOM = 8;
  DT_WORDBREAK = $10;
  DT_SINGLELINE = $20;
  DT_EXPANDTABS = $40;
  DT_NOCLIP = $100;
  DT_CALCRECT = $400;
  DT_NOPREFIX = $800;
  DT_EDITCONTROL = $2000;
  DT_END_ELLIPSIS = $8000;
  DT_RTLREADING = $20000;

  { Regions }
  RGN_AND = 1;
  RGN_OR = 2;
  RGN_XOR = 3;
  RGN_DIFF = 4;
  RGN_COPY = 5;
  ERROR = 0;
  NULLREGION = 1;
  SIMPLEREGION = 2;
  COMPLEXREGION = 3;
  ALTERNATE = 1;
  WINDING = 2;

  { GetDeviceCaps }
  HORZRES = 8;
  VERTRES = 10;
  BITSPIXEL = 12;
  PLANES = 14;
  NUMCOLORS = 24;
  LOGPIXELSX = 88;
  LOGPIXELSY = 90;
  PHYSICALWIDTH = 110;
  PHYSICALHEIGHT = 111;
  PHYSICALOFFSETX = 112;
  PHYSICALOFFSETY = 113;

  { GetSystemMetrics }
  SM_CXSCREEN = 0;
  SM_CYSCREEN = 1;
  SM_CXVSCROLL = 2;
  SM_CYHSCROLL = 3;

  MK_LBUTTON = 1;
  MK_RBUTTON = 2;
  MK_SHIFT = 4;
  MK_CONTROL = 8;
  MK_MBUTTON = 16;

  { The names of keys that Vcl.Controls does not have }
  VK_LBUTTON = vkLButton;
  VK_RBUTTON = vkRButton;
  VK_CANCEL = vkCancel;
  VK_MBUTTON = vkMButton;
  VK_CLEAR = vkClear;
  VK_PAUSE = vkPause;
  VK_CAPITAL = vkCapital;
  VK_ADD = vkAdd;
  VK_SUBTRACT = vkSubtract;
  VK_MULTIPLY = vkMultiply;
  VK_DIVIDE = vkDivide;
  VK_DECIMAL = vkDecimal;
  VK_NUMPAD0 = vkNumpad0;
  VK_NUMPAD9 = vkNumpad9;
  VK_LWIN = vkLWin;
  VK_RWIN = vkRWin;
  VK_APPS = vkApps;
  VK_0 = Ord('0');
  VK_9 = Ord('9');
  VK_A = Ord('A');
  VK_B = Ord('B');
  VK_C = Ord('C');
  VK_D = Ord('D');
  VK_E = Ord('E');
  VK_F = Ord('F');
  VK_G = Ord('G');
  VK_H = Ord('H');
  VK_I = Ord('I');
  VK_J = Ord('J');
  VK_K = Ord('K');
  VK_L = Ord('L');
  VK_M = Ord('M');
  VK_N = Ord('N');
  VK_O = Ord('O');
  VK_P = Ord('P');
  VK_Q = Ord('Q');
  VK_R = Ord('R');
  VK_S = Ord('S');
  VK_T = Ord('T');
  VK_U = Ord('U');
  VK_V = Ord('V');
  VK_W = Ord('W');
  VK_X = Ord('X');
  VK_Y = Ord('Y');
  VK_Z = Ord('Z');
  VK_BACK = Vcl.Controls.VK_BACK;
  VK_TAB = Vcl.Controls.VK_TAB;
  VK_RETURN = Vcl.Controls.VK_RETURN;
  VK_SHIFT = Vcl.Controls.VK_SHIFT;
  VK_CONTROL = Vcl.Controls.VK_CONTROL;
  VK_MENU = Vcl.Controls.VK_MENU;
  VK_ESCAPE = Vcl.Controls.VK_ESCAPE;
  VK_SPACE = Vcl.Controls.VK_SPACE;
  VK_PRIOR = Vcl.Controls.VK_PRIOR;
  VK_NEXT = Vcl.Controls.VK_NEXT;
  VK_END = Vcl.Controls.VK_END;
  VK_HOME = Vcl.Controls.VK_HOME;
  VK_LEFT = Vcl.Controls.VK_LEFT;
  VK_UP = Vcl.Controls.VK_UP;
  VK_RIGHT = Vcl.Controls.VK_RIGHT;
  VK_DOWN = Vcl.Controls.VK_DOWN;
  VK_INSERT = Vcl.Controls.VK_INSERT;
  VK_DELETE = Vcl.Controls.VK_DELETE;
  VK_F1 = Vcl.Controls.VK_F1;
  VK_F2 = Vcl.Controls.VK_F2;
  VK_F3 = Vcl.Controls.VK_F3;
  VK_F4 = Vcl.Controls.VK_F4;
  VK_F5 = Vcl.Controls.VK_F5;
  VK_F6 = Vcl.Controls.VK_F6;
  VK_F7 = Vcl.Controls.VK_F7;
  VK_F8 = Vcl.Controls.VK_F8;
  VK_F9 = Vcl.Controls.VK_F9;
  VK_F10 = Vcl.Controls.VK_F10;
  VK_F11 = Vcl.Controls.VK_F11;
  VK_F12 = Vcl.Controls.VK_F12;

implementation

end.
