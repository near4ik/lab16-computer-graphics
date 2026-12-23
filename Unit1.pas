unit Unit1;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, ExtCtrls,
  StdCtrls, ComCtrls, Math;

type
  TVec3 = record
    X, Y, Z: real;
  end;

  TMaterial = record
    Name: string;
    Ka, Kd, Ks: TVec3;
    Ns: real;
    Illum: Integer;
  end;

  TFace = record
    VertIdx: array of Integer;
    MatIdx: Integer;
  end;

  { TForm1 }

  TForm1 = class(TForm)
    PaintBox1: TPaintBox;
    PanelTop: TPanel;
    ButtonOpenObj: TButton;
    ButtonResetView: TButton;
    CheckBoxWireframe: TCheckBox;
    LabelInfo: TLabel;
    OpenDialog1: TOpenDialog;

    procedure FormCreate(Sender: TObject);
    procedure ButtonOpenObjClick(Sender: TObject);
    procedure ButtonResetViewClick(Sender: TObject);
    procedure CheckBoxWireframeChange(Sender: TObject);
    procedure PaintBox1Paint(Sender: TObject);
    procedure PaintBox1MouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure PaintBox1MouseMove(Sender: TObject; Shift: TShiftState; X,
      Y: Integer);
    procedure PaintBox1MouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
  private
    Vertices: array of TVec3;
    Faces: array of TFace;
    Materials: array of TMaterial;
    ObjFileName: string;
    MtlFileName: string;

    AngleX, AngleY: real;
    Dragging: Boolean;
    LastX, LastY: Integer;

    procedure ClearModel;
    function FindMaterial(const AName: string): Integer;
    procedure LoadMTL(const AFileName: string);
    procedure LoadOBJ(const AFileName: string);
    function RotatePoint(const p: TVec3): TVec3;
    function ColorFromVec(const v: TVec3; Shade: real): TColor;
  public
  end;

var
  Form1: TForm1;

implementation

{$R *.lfm}

procedure TForm1.FormCreate(Sender: TObject);
begin
  Caption := 'Form1';
  AngleX := 0.45;
  AngleY := -0.60;
  Dragging := False;
  ClearModel;
  OpenDialog1.Filter := 'Wavefront OBJ (*.obj)|*.obj|All files (*.*)|*.*';
  LabelInfo.Caption := 'Нажмите "Открыть OBJ" для загрузки 3D-модели и связанного MTL-файла.';
end;

procedure TForm1.ClearModel;
begin
  SetLength(Vertices, 0);
  SetLength(Faces, 0);
  SetLength(Materials, 0);
  ObjFileName := '';
  MtlFileName := '';
end;

function TForm1.FindMaterial(const AName: string): Integer;
var
  i: Integer;
begin
  for i := 0 to High(Materials) do
    if SameText(Materials[i].Name, AName) then
      Exit(i);
  Result := -1;
end;

procedure TForm1.LoadMTL(const AFileName: string);
var
  sl, parts: TStringList;
  i, curMat: Integer;
  line, key: string;
  fs: TFormatSettings;
  r, g, b: real;
begin
  SetLength(Materials, 0);
  if not FileExists(AFileName) then Exit;

  MtlFileName := ExtractFileName(AFileName);
  fs := DefaultFormatSettings;
  fs.DecimalSeparator := '.';

  sl := TStringList.Create;
  parts := TStringList.Create;
  try
    sl.LoadFromFile(AFileName);
    parts.Delimiter := ' ';
    parts.StrictDelimiter := False;
    curMat := -1;

    for i := 0 to sl.Count - 1 do
    begin
      line := Trim(sl[i]);
      if (line = '') or (line[1] = '#') then Continue;
      if Pos('#', line) > 0 then
        line := Trim(Copy(line, 1, Pos('#', line) - 1));

      parts.DelimitedText := line;
      if parts.Count < 2 then Continue;
      key := LowerCase(parts[0]);

      if key = 'newmtl' then
      begin
        curMat := Length(Materials);
        SetLength(Materials, curMat + 1);
        Materials[curMat].Name := parts[1];
        Materials[curMat].Ka.X := 0.2; Materials[curMat].Ka.Y := 0.2; Materials[curMat].Ka.Z := 0.2;
        Materials[curMat].Kd.X := 0.7; Materials[curMat].Kd.Y := 0.7; Materials[curMat].Kd.Z := 0.7;
        Materials[curMat].Ks.X := 0.0; Materials[curMat].Ks.Y := 0.0; Materials[curMat].Ks.Z := 0.0;
        Materials[curMat].Ns := 10.0;
        Materials[curMat].Illum := 1;
      end
      else if (key = 'kd') and (curMat >= 0) and (parts.Count >= 4) then
      begin
        if TryStrToFloat(parts[1], r, fs) and
           TryStrToFloat(parts[2], g, fs) and
           TryStrToFloat(parts[3], b, fs) then
        begin
          Materials[curMat].Kd.X := r;
          Materials[curMat].Kd.Y := g;
          Materials[curMat].Kd.Z := b;
        end;
      end
      else if (key = 'ka') and (curMat >= 0) and (parts.Count >= 4) then
      begin
        if TryStrToFloat(parts[1], r, fs) and
           TryStrToFloat(parts[2], g, fs) and
           TryStrToFloat(parts[3], b, fs) then
        begin
          Materials[curMat].Ka.X := r;
          Materials[curMat].Ka.Y := g;
          Materials[curMat].Ka.Z := b;
        end;
      end
      else if (key = 'ks') and (curMat >= 0) and (parts.Count >= 4) then
      begin
        if TryStrToFloat(parts[1], r, fs) and
           TryStrToFloat(parts[2], g, fs) and
           TryStrToFloat(parts[3], b, fs) then
        begin
          Materials[curMat].Ks.X := r;
          Materials[curMat].Ks.Y := g;
          Materials[curMat].Ks.Z := b;
        end;
      end
      else if (key = 'ns') and (curMat >= 0) and (parts.Count >= 2) then
        TryStrToFloat(parts[1], Materials[curMat].Ns, fs)
      else if (key = 'illum') and (curMat >= 0) and (parts.Count >= 2) then
        TryStrToInt(parts[1], Materials[curMat].Illum);
    end;
  finally
    parts.Free;
    sl.Free;
  end;
end;

procedure TForm1.LoadOBJ(const AFileName: string);
var
  sl, parts: TStringList;
  i, j, curMat, slashPos, vIdx: Integer;
  line, key, token, dir: string;
  fs: TFormatSettings;
  x, y, z: real;
  fIdx: Integer;
begin
  ClearModel;
  if not FileExists(AFileName) then Exit;

  ObjFileName := ExtractFileName(AFileName);
  dir := ExtractFilePath(AFileName);
  fs := DefaultFormatSettings;
  fs.DecimalSeparator := '.';

  sl := TStringList.Create;
  parts := TStringList.Create;
  try
    sl.LoadFromFile(AFileName);
    parts.Delimiter := ' ';
    parts.StrictDelimiter := False;
    curMat := -1;

    for i := 0 to sl.Count - 1 do
    begin
      line := Trim(sl[i]);
      if (line = '') or (line[1] = '#') then Continue;
      parts.DelimitedText := line;
      if parts.Count < 2 then Continue;
      key := LowerCase(parts[0]);

      if key = 'mtllib' then
        LoadMTL(dir + parts[1])
      else if key = 'usemtl' then
        curMat := FindMaterial(parts[1])
      else if (key = 'v') and (parts.Count >= 4) then
      begin
        if TryStrToFloat(parts[1], x, fs) and
           TryStrToFloat(parts[2], y, fs) and
           TryStrToFloat(parts[3], z, fs) then
        begin
          j := Length(Vertices);
          SetLength(Vertices, j + 1);
          Vertices[j].X := x;
          Vertices[j].Y := y;
          Vertices[j].Z := z;
        end;
      end
      else if (key = 'f') and (parts.Count >= 4) then
      begin
        fIdx := Length(Faces);
        SetLength(Faces, fIdx + 1);
        Faces[fIdx].MatIdx := curMat;
        SetLength(Faces[fIdx].VertIdx, parts.Count - 1);
        for j := 1 to parts.Count - 1 do
        begin
          token := parts[j];
          slashPos := Pos('/', token);
          if slashPos > 0 then
            token := Copy(token, 1, slashPos - 1);
          if TryStrToInt(token, vIdx) then
            Faces[fIdx].VertIdx[j - 1] := vIdx - 1
          else
            Faces[fIdx].VertIdx[j - 1] := 0;
        end;
      end;
    end;
  finally
    parts.Free;
    sl.Free;
  end;

  LabelInfo.Caption := Format('Файл: %s | MTL: %s | Вершин: %d | Граней: %d | Материалов: %d',
    [ObjFileName, MtlFileName, Length(Vertices), Length(Faces), Length(Materials)]);
  PaintBox1.Invalidate;
end;

function TForm1.RotatePoint(const p: TVec3): TVec3;
var
  x1, y1, z1, x2, y2, z2: real;
begin
  x1 := p.X * cos(AngleY) + p.Z * sin(AngleY);
  y1 := p.Y;
  z1 := -p.X * sin(AngleY) + p.Z * cos(AngleY);
  x2 := x1;
  y2 := y1 * cos(AngleX) - z1 * sin(AngleX);
  z2 := y1 * sin(AngleX) + z1 * cos(AngleX);
  Result.X := x2;
  Result.Y := y2;
  Result.Z := z2;
end;

function TForm1.ColorFromVec(const v: TVec3; Shade: real): TColor;
var
  r, g, b: Integer;
begin
  r := EnsureRange(Round(v.X * Shade * 255), 0, 255);
  g := EnsureRange(Round(v.Y * Shade * 255), 0, 255);
  b := EnsureRange(Round(v.Z * Shade * 255), 0, 255);
  Result := RGB(r, g, b);
end;

procedure TForm1.PaintBox1Paint(Sender: TObject);
var
  cnv: TCanvas;
  i, j, k, tmp, cx, cy: Integer;
  rotV: array of TVec3;
  order: array of Integer;
  avgZ: array of real;
  pts: array of TPoint;
  minX, maxX, minY, maxY, minZ, maxZ, scale, span, tZ: real;
  center, a, b, nVec: TVec3;
  lenN, shade: real;
  matColor: TColor;
  kdVec: TVec3;
begin
  cnv := PaintBox1.Canvas;
  cnv.Brush.Color := clWhite;
  cnv.FillRect(PaintBox1.ClientRect);

  if (Length(Vertices) = 0) or (Length(Faces) = 0) then Exit;

  minX := Vertices[0].X; maxX := minX;
  minY := Vertices[0].Y; maxY := minY;
  minZ := Vertices[0].Z; maxZ := minZ;
  for i := 1 to High(Vertices) do
  begin
    if Vertices[i].X < minX then minX := Vertices[i].X;
    if Vertices[i].X > maxX then maxX := Vertices[i].X;
    if Vertices[i].Y < minY then minY := Vertices[i].Y;
    if Vertices[i].Y > maxY then maxY := Vertices[i].Y;
    if Vertices[i].Z < minZ then minZ := Vertices[i].Z;
    if Vertices[i].Z > maxZ then maxZ := Vertices[i].Z;
  end;
  center.X := (minX + maxX) * 0.5;
  center.Y := (minY + maxY) * 0.5;
  center.Z := (minZ + maxZ) * 0.5;
  span := Max(Max(maxX - minX, maxY - minY), maxZ - minZ);
  if span < 0.001 then span := 1;
  scale := Min(PaintBox1.Width, PaintBox1.Height) * 0.58 / span;

  SetLength(rotV, Length(Vertices));
  for i := 0 to High(Vertices) do
  begin
    a.X := Vertices[i].X - center.X;
    a.Y := Vertices[i].Y - center.Y;
    a.Z := Vertices[i].Z - center.Z;
    rotV[i] := RotatePoint(a);
  end;

  SetLength(order, Length(Faces));
  SetLength(avgZ, Length(Faces));
  for i := 0 to High(Faces) do
  begin
    order[i] := i;
    tZ := 0;
    for j := 0 to High(Faces[i].VertIdx) do
      tZ := tZ + rotV[Faces[i].VertIdx[j]].Z;
    avgZ[i] := tZ / Length(Faces[i].VertIdx);
  end;
  for i := 0 to High(order) - 1 do
    for j := i + 1 to High(order) do
      if avgZ[order[i]] > avgZ[order[j]] then
      begin
        tmp := order[i];
        order[i] := order[j];
        order[j] := tmp;
      end;

  cx := PaintBox1.Width div 2;
  cy := PaintBox1.Height div 2;

  for k := 0 to High(order) do
  begin
    i := order[k];
    SetLength(pts, Length(Faces[i].VertIdx));
    for j := 0 to High(Faces[i].VertIdx) do
    begin
      a := rotV[Faces[i].VertIdx[j]];
      pts[j].X := cx + Round(a.X * scale);
      pts[j].Y := cy - Round(a.Y * scale);
    end;

    shade := 1.0;
    if Length(Faces[i].VertIdx) >= 3 then
    begin
      a.X := rotV[Faces[i].VertIdx[1]].X - rotV[Faces[i].VertIdx[0]].X;
      a.Y := rotV[Faces[i].VertIdx[1]].Y - rotV[Faces[i].VertIdx[0]].Y;
      a.Z := rotV[Faces[i].VertIdx[1]].Z - rotV[Faces[i].VertIdx[0]].Z;
      b.X := rotV[Faces[i].VertIdx[2]].X - rotV[Faces[i].VertIdx[0]].X;
      b.Y := rotV[Faces[i].VertIdx[2]].Y - rotV[Faces[i].VertIdx[0]].Y;
      b.Z := rotV[Faces[i].VertIdx[2]].Z - rotV[Faces[i].VertIdx[0]].Z;
      nVec.X := a.Y * b.Z - a.Z * b.Y;
      nVec.Y := a.Z * b.X - a.X * b.Z;
      nVec.Z := a.X * b.Y - a.Y * b.X;
      lenN := Sqrt(nVec.X * nVec.X + nVec.Y * nVec.Y + nVec.Z * nVec.Z);
      if lenN > 1e-6 then
        shade := 0.72 + 0.28 * Abs(nVec.Z / lenN);
    end;

    if (Faces[i].MatIdx >= 0) and (Faces[i].MatIdx <= High(Materials)) then
      kdVec := Materials[Faces[i].MatIdx].Kd
    else
    begin
      kdVec.X := 0.7; kdVec.Y := 0.7; kdVec.Z := 0.7;
    end;
    matColor := ColorFromVec(kdVec, shade);

    cnv.Brush.Style := bsSolid;
    cnv.Brush.Color := matColor;
    if CheckBoxWireframe.Checked then
    begin
      cnv.Pen.Color := RGB(40, 40, 40);
      cnv.Pen.Width := 1;
    end
    else
      cnv.Pen.Color := matColor;

    cnv.Polygon(pts);
  end;
end;

procedure TForm1.ButtonOpenObjClick(Sender: TObject);
begin
  if OpenDialog1.Execute then
    LoadOBJ(OpenDialog1.FileName);
end;

procedure TForm1.ButtonResetViewClick(Sender: TObject);
begin
  AngleX := 0.45;
  AngleY := -0.60;
  PaintBox1.Invalidate;
end;

procedure TForm1.CheckBoxWireframeChange(Sender: TObject);
begin
  PaintBox1.Invalidate;
end;

procedure TForm1.PaintBox1MouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then
  begin
    Dragging := True;
    LastX := X;
    LastY := Y;
  end;
end;

procedure TForm1.PaintBox1MouseMove(Sender: TObject; Shift: TShiftState; X,
  Y: Integer);
begin
  if Dragging then
  begin
    AngleY := AngleY + (X - LastX) * 0.01;
    AngleX := AngleX + (Y - LastY) * 0.01;
    LastX := X;
    LastY := Y;
    PaintBox1.Invalidate;
  end;
end;

procedure TForm1.PaintBox1MouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  Dragging := False;
end;

end.
