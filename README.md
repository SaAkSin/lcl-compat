# LCL 호환 유닛
> Lazarus 컴포넌트를 아띠 스튜디오의 VCL로 옮길 때 필요한 이름과 함수를 모은 패키지입니다

Lazarus 컴포넌트는 VCL에 없는 `LCLType`, `LCLIntf` 유닛을 씁니다. 이 패키지는 그 이름들을 아띠 스튜디오의 VCL 위에 새로 만든 것입니다. Lazarus의 소스를 가져오지 않았고, 화면은 모두 VCL이 그립니다.

보통은 직접 설치하지 않습니다. [HtmlViewer](https://github.com/SaAkSin/htmlviewer)처럼 이 패키지가 필요한 패키지를 설치하면 함께 설치됩니다.

## 설치

```sh
arti add saaksin/lcl-compat
```

## VCL과 충돌하지 않습니다

- VCL에 있는 이름(`Controls`, `Graphics`, `Forms` 등)의 유닛은 만들지 않습니다.
- `TCanvas`나 `TWinControl`을 따로 두지 않고 VCL의 것을 그대로 씁니다. 그래서 옮긴 컴포넌트는 보통의 VCL 컴포넌트입니다.
- 이벤트 루프는 VCL의 것 하나뿐입니다. 윈도우 메시지를 흉내 내지 않습니다.
- 이 패키지를 쓰지 않는 프로젝트에는 아무 영향이 없습니다.

## 들어 있는 것

| 유닛 | 내용 |
| --- | --- |
| `LCLType` | `HDC`, `HWND`, `HRGN` 같은 형, `TTextMetric`, `VK_`, `DT_`, `TA_` 등의 상수 |
| `LCLIntf` | 글자 재기와 그리기, 자르기 영역, 원점 옮기기, 마우스 위치, `OpenURL`, `OpenDocument` |

`LCLIntf`를 `uses`에 넣으면 VCL의 `TCanvas`와 `TWinControl`에 `Handle`이 생깁니다. 윈도우의 핸들이 아니라 이 패키지의 함수에 넘기는 값입니다.

## 사용 예

```pascal
uses
  Types, Vcl.Graphics, Vcl.Controls, LCLType, LCLIntf;

procedure TGauge.Paint;
var
  R: TRect;
begin
  R := ClientRect;
  IntersectClipRect(Canvas.Handle, 0, 0, Width div 2, Height);
  SetBkMode(Canvas.Handle, TRANSPARENT);
  DrawText(Canvas.Handle, '절반만 보입니다', -1, R, DT_CENTER or DT_VCENTER or DT_SINGLELINE);
  ReleaseCanvas(Canvas);
end;
```

- 자르기 영역이나 원점을 바꾸었으면 `Paint` 끝에서 `ReleaseCanvas`를 부릅니다. 직접 만든 캔버스를 해제하기 전에도 부릅니다.
- 여러 사각형이나 다각형으로 된 영역은 그것을 둘러싼 사각형으로 자릅니다. `PtInRegion`은 정확한 모양으로 답합니다.
- 메시지를 받는 컴포넌트는 VCL의 메서드를 재정의하도록 고쳐야 합니다. `SendMessage`, `PostMessage`는 없습니다.

## 시험

Free Pascal 3.2.4와 아띠 스튜디오의 소스가 필요합니다. 옆 폴더에 없으면 `ARTI_STUDIO`에 위치를 적습니다. 화면 없이 리눅스에서도 됩니다.

```sh
tests/run.sh
```

## 라이선스

[MIT](LICENSE.txt)입니다.
