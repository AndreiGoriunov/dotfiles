param(
    [switch]$Preview
)

$ErrorActionPreference = 'Stop'

try {
    $assemblies = 'PresentationCore', 'PresentationFramework', 'WindowsBase', 'System.Xaml', 'System.Windows.Forms', 'System.Drawing'
    foreach ($name in $assemblies) {
        Add-Type -AssemblyName $name
    }

    $overlaySource = @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Drawing = System.Drawing;
using Forms = System.Windows.Forms;

public static class SingularityShutdown
{
    private delegate bool EnumWindowsProc(IntPtr window, IntPtr parameter);

    [StructLayout(LayoutKind.Sequential)]
    private struct NativeRect
    {
        public int Left, Top, Right, Bottom;
    }

    [DllImport("user32.dll")]
    private static extern bool SetProcessDpiAwarenessContext(IntPtr value);

    [DllImport("user32.dll")]
    private static extern bool SetProcessDPIAware();

    [DllImport("user32.dll")]
    private static extern bool SystemParametersInfo(uint action, uint parameter, ref bool value, uint update);

    [DllImport("user32.dll")]
    private static extern bool EnumWindows(EnumWindowsProc callback, IntPtr parameter);

    [DllImport("user32.dll")]
    private static extern bool IsWindowVisible(IntPtr window);

    [DllImport("user32.dll")]
    private static extern bool IsIconic(IntPtr window);

    [DllImport("user32.dll")]
    private static extern int GetWindowLong(IntPtr window, int index);

    [DllImport("user32.dll")]
    private static extern bool GetWindowRect(IntPtr window, out NativeRect rect);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int GetClassName(IntPtr window, StringBuilder name, int capacity);

    [DllImport("dwmapi.dll")]
    private static extern int DwmGetWindowAttribute(IntPtr window, int attribute, out int value, int size);

    [DllImport("dwmapi.dll", EntryPoint = "DwmGetWindowAttribute")]
    private static extern int DwmGetWindowRect(IntPtr window, int attribute, out NativeRect value, int size);

    public static int Run(bool preview)
    {
        if (!SetProcessDpiAwarenessContext(new IntPtr(-4)))
            SetProcessDPIAware();

        Drawing.Rectangle screen = Forms.SystemInformation.VirtualScreen;
        if (screen.Width <= 0 || screen.Height <= 0)
            throw new InvalidOperationException("Windows reported an invalid virtual desktop size.");

        List<Int32Rect> windows = FindWindows(screen);
        BitmapSource desktop = Capture(screen);
        List<Int32Rect> monitors = new List<Int32Rect>();
        foreach (Forms.Screen monitor in Forms.Screen.AllScreens)
            monitors.Add(Relative(monitor.Bounds, screen));
        Int32Rect focus = Relative(Forms.Screen.FromPoint(Forms.Cursor.Position).Bounds, screen);

        SingularityScene scene = new SingularityScene(desktop, monitors, focus, windows, IsReducedMotionEnabled());
        SingularityWindow window = new SingularityWindow(scene, screen, preview);
        window.ShowDialog();
        return window.ExitCode;
    }

    private static bool IsReducedMotionEnabled()
    {
        bool animationsEnabled = true;
        return !SystemParametersInfo(0x1042, 0, ref animationsEnabled, 0) || !animationsEnabled;
    }

    private static BitmapSource Capture(Drawing.Rectangle screen)
    {
        using (Drawing.Bitmap bitmap = new Drawing.Bitmap(screen.Width, screen.Height, Drawing.Imaging.PixelFormat.Format32bppRgb))
        {
            using (Drawing.Graphics graphics = Drawing.Graphics.FromImage(bitmap))
                graphics.CopyFromScreen(screen.Location, Drawing.Point.Empty, screen.Size, Drawing.CopyPixelOperation.SourceCopy);
            Drawing.Imaging.BitmapData data = bitmap.LockBits(
                new Drawing.Rectangle(Drawing.Point.Empty, screen.Size),
                Drawing.Imaging.ImageLockMode.ReadOnly,
                Drawing.Imaging.PixelFormat.Format32bppRgb);
            try
            {
                BitmapSource source = BitmapSource.Create(screen.Width, screen.Height, 96, 96, PixelFormats.Bgr32, null,
                    data.Scan0, data.Stride * screen.Height, data.Stride);
                source.Freeze();
                return source;
            }
            finally
            {
                bitmap.UnlockBits(data);
            }
        }
    }

    // Top-level windows in z-order (topmost first) become tiles that fall into the hole.
    private static List<Int32Rect> FindWindows(Drawing.Rectangle screen)
    {
        List<Int32Rect> windows = new List<Int32Rect>();
        StringBuilder className = new StringBuilder(64);
        EnumWindows(delegate(IntPtr window, IntPtr parameter)
        {
            if (windows.Count >= 40)
                return false;
            if (!IsWindowVisible(window) || IsIconic(window))
                return true;
            int cloaked;
            if (DwmGetWindowAttribute(window, 14, out cloaked, 4) == 0 && cloaked != 0)
                return true;
            // Click-through overlays, such as tacky-borders frames, duplicate the window below them.
            if ((GetWindowLong(window, -20) & 0x20) != 0)
                return true;
            className.Length = 0;
            GetClassName(window, className, className.Capacity);
            string name = className.ToString();
            if (name == "Progman" || name == "WorkerW")
                return true;
            NativeRect bounds;
            if (DwmGetWindowRect(window, 9, out bounds, Marshal.SizeOf(typeof(NativeRect))) != 0 && !GetWindowRect(window, out bounds))
                return true;
            Drawing.Rectangle rect = Drawing.Rectangle.Intersect(screen,
                Drawing.Rectangle.FromLTRB(bounds.Left, bounds.Top, bounds.Right, bounds.Bottom));
            if (rect.Width >= 24 && rect.Height >= 24)
                windows.Add(Relative(rect, screen));
            return true;
        }, IntPtr.Zero);
        return windows;
    }

    private static Int32Rect Relative(Drawing.Rectangle rect, Drawing.Rectangle screen)
    {
        return new Int32Rect(rect.X - screen.X, rect.Y - screen.Y, rect.Width, rect.Height);
    }
}

public sealed class SingularityScene
{
    private const double Wake = 0.6;
    private const double Hold = 2.0;
    private const double Infall = 2.8;
    private const double DiskEnd = 3.4;
    private const double Collapse = 4.2;
    private const double Impact = 5.2;
    private const double Golden = 5.35;
    private const double Expand = 5.45;
    private const double Black = 6.95;
    private const double End = 7.45;
    private const double PointRadius = 1.5;

    private sealed class Tile
    {
        public ImageBrush Brush;
        public Rect Bounds;
    }

    private struct Star
    {
        public double Angle, Radius, Delay, Flight, Size;
    }

    private struct Ejecta
    {
        public double Angle, Reach, Size;
    }

    private struct SupernovaRay
    {
        public double Angle, Length, Width;
    }

    private readonly Ejecta[] ejecta = new Ejecta[260];
    private readonly SupernovaRay[] supernovaRays = new SupernovaRay[14];
    private readonly BitmapSource desktop;
    private readonly List<Tile> tiles = new List<Tile>();
    private readonly Star[] stars = new Star[180];
    private readonly Rect bounds;
    private readonly Point center;
    private readonly double unit;
    private readonly double cover;
    private readonly bool reducedMotion;
    private readonly Geometry flare;
    private readonly Geometry streaks;
    private readonly DrawingGroup light = new DrawingGroup();
    private readonly Bloom bloom;

    public SingularityScene(BitmapSource desktop, IList<Int32Rect> monitors, Int32Rect focus, IList<Int32Rect> windows, bool reducedMotion)
    {
        this.desktop = desktop;
        this.reducedMotion = reducedMotion;
        bounds = new Rect(0, 0, desktop.PixelWidth, desktop.PixelHeight);
        center = new Point(focus.X + focus.Width / 2.0, focus.Y + focus.Height / 2.0);
        unit = Math.Min(focus.Width / 1200.0, focus.Height / 675.0);
        foreach (Point corner in new[] { bounds.TopLeft, bounds.TopRight, bounds.BottomLeft, bounds.BottomRight })
            cover = Math.Max(cover, (corner - center).Length);
        cover += 64 * unit;

        foreach (Int32Rect rect in windows.Count > 0 ? windows : monitors)
        {
            CroppedBitmap image = new CroppedBitmap(desktop, rect);
            image.Freeze();
            Tile tile = new Tile();
            tile.Brush = new ImageBrush(image);
            tile.Bounds = new Rect(rect.X, rect.Y, rect.Width, rect.Height);
            tiles.Add(tile);
        }

        for (int i = 0; i < stars.Length; i++)
        {
            stars[i].Angle = i * 2.399;
            stars[i].Radius = 850 + Fraction(Math.Sin(i * 17.13 + 4) * 43758.5453) * 500;
            stars[i].Delay = Wake + Fraction(Math.Sin(i * 41.73 + 7) * 19341.371) * 0.55;
            stars[i].Flight = 1 + Fraction(Math.Sin(i * 13.79 + 2) * 37291.819) * 0.65;
            stars[i].Size = 0.7 + Fraction(Math.Sin(i * 29.11 + 3) * 7139.137) * 0.9;
        }

        for (int i = 0; i < ejecta.Length; i++)
        {
            ejecta[i].Angle = Fraction(Math.Sin(i * 12.9898) * 43758.5453) * Math.PI * 2;
            ejecta[i].Reach = 250 + Fraction(Math.Sin(i * 78.233) * 24634.6345) * 900;
            ejecta[i].Size = 0.6 + Fraction(Math.Sin(i * 39.425) * 11057.31) * 1.8;
        }
        for (int i = 0; i < supernovaRays.Length; i++)
        {
            supernovaRays[i].Angle = i / 14.0 * Math.PI * 2 + Fraction(Math.Sin(i * 5.3) * 9137.1) * 0.3;
            supernovaRays[i].Length = 260 + Fraction(Math.Sin(i * 7.7) * 3121.7) * 420;
            supernovaRays[i].Width = 3 + Fraction(Math.Sin(i * 3.1) * 7713.3) * 6;
        }

        flare = CreateFlare();
        streaks = CreateStreaks(monitors);
        bloom = new Bloom(light, bounds.Width, bounds.Height, unit);
    }

    public double Duration
    {
        get { return reducedMotion ? 1.1 : End + Hold; }
    }

    // Render each phase offscreen once so JIT and first-use costs never land mid-animation.
    public void Warm()
    {
        if (reducedMotion)
            return;
        foreach (double t in new[] { 1.5, 3.0, 4.5, Impact + 0.02, Golden + 0.05, Expand + 0.05, Expand + 0.8 })
        {
            DrawingVisual visual = new DrawingVisual();
            using (DrawingContext dc = visual.RenderOpen())
                Render(dc, t + Hold);
        }
    }

    public void Render(DrawingContext dc, double clock)
    {
        // Phase time pauses at Wake for Hold seconds; spin and shake keep the real clock.
        double t = clock < Wake ? clock : Math.Max(Wake, clock - Hold);
        dc.DrawRectangle(Brushes.Black, null, bounds);
        if (reducedMotion)
        {
            DrawDesktop(dc, 0);
            Shade(dc, Clamp(t / Wake));
            return;
        }

        double pull = Ease(Clamp((t - Wake) / (Infall - Wake)));
        double diskPull = Math.Pow(Clamp((t - Wake) / (DiskEnd - Wake)), 1.6);
        double collapse = Ease(Clamp((t - Wake) / (Collapse - Wake)));
        double visible = Ease(Clamp(t / Wake));
        Point hole = center + HoleOffset(t, clock) * unit;

        if (t < Infall)
        {
            DrawDesktop(dc, pull);
            Shade(dc, 0.2 * visible + 0.8 * pull);
        }
        if (t >= Black)
            return;
        if (t >= Impact && t < Golden)
        {
            DrawImpact(dc, t);
            return;
        }
        if (t >= Golden && t < Expand)
        {
            DrawGolden(dc, t);
            return;
        }
        if (t >= Expand)
        {
            DrawSupernova(dc, t);
            return;
        }
        if (t >= Collapse && t < Impact)
        {
            dc.DrawEllipse(null, new Pen(new SolidColorBrush(Rgb(0xffe4bc, 1)), 1.1 * unit), hole, PointRadius * unit, PointRadius * unit);
            return;
        }

        double radius = (PointRadius + (36 - PointRadius) * (1 - collapse)) * unit;
        double inner = Math.Max(0.1, radius - 0.6 * unit);
        using (DrawingContext lc = light.Open())
        {
            lc.PushClip(new CombinedGeometry(GeometryCombineMode.Exclude, new RectangleGeometry(bounds), new EllipseGeometry(hole, inner, inner)));
            if (t < Infall)
                DrawStars(lc, t);
            if (t < DiskEnd)
                DrawDisk(lc, hole, clock, pull, diskPull, visible);
            lc.Pop();
            double width = 1.1 + 1.3 * (1 - collapse);
            lc.DrawEllipse(null, new Pen(new SolidColorBrush(Rgb(0xffe4bc, visible)), width * unit), hole, radius, radius);
        }
        bloom.Draw(dc, visible * Math.Pow(1 - collapse, 2));
        dc.DrawDrawing(light);
        dc.DrawEllipse(Brushes.Black, null, hole, inner, inner);
    }

    private void DrawDesktop(DrawingContext dc, double pull)
    {
        dc.DrawImage(desktop, bounds);
        foreach (Tile tile in tiles)
            dc.DrawRectangle(Brushes.Black, null, tile.Bounds);
        if (pull >= 1)
            return;
        for (int i = tiles.Count - 1; i >= 0; i--)
        {
            Rect rect = tiles[i].Bounds;
            double angle = pull * (2 + (i % 4) * 0.4);
            Vector offset = new Point(rect.X + rect.Width / 2, rect.Y + rect.Height / 2) - center;
            double cos = Math.Cos(angle);
            double sin = Math.Sin(angle);
            Matrix matrix = Matrix.Identity;
            matrix.Scale(Math.Max(0.001, 1 - pull), Math.Max(0.001, 1 - pull * 0.95));
            matrix.Rotate(angle * 180 / Math.PI);
            matrix.Translate(
                center.X + (offset.X * cos - offset.Y * sin) * (1 - pull),
                center.Y + (offset.X * sin + offset.Y * cos) * (1 - pull));
            tiles[i].Brush.Opacity = 1 - pull;
            dc.PushTransform(new MatrixTransform(matrix));
            dc.DrawRectangle(tiles[i].Brush, null, new Rect(-rect.Width / 2, -rect.Height / 2, rect.Width, rect.Height));
            dc.Pop();
        }
    }

    private void Shade(DrawingContext dc, double alpha)
    {
        dc.DrawRectangle(new SolidColorBrush(Color.FromArgb((byte)Math.Round(255 * Clamp(alpha)), 0, 0, 0)), null, bounds);
    }

    private Point StarPoint(Star star, double t)
    {
        double progress = Clamp((t - star.Delay) / star.Flight);
        double radius = star.Radius * Math.Pow(1 - progress, 1.65) * unit;
        double angle = star.Angle + progress * progress * 2.4;
        return new Point(center.X + Math.Cos(angle) * radius, center.Y + Math.Sin(angle) * radius);
    }

    private void DrawStars(DrawingContext dc, double t)
    {
        foreach (Star star in stars)
        {
            double progress = Clamp((t - star.Delay) / star.Flight);
            if (progress <= 0 || progress >= 1)
                continue;
            double lag = 0.07 + progress * 0.1;
            double alpha = Clamp(progress * 12);
            Point tail = StarPoint(star, t - lag);
            Point head = StarPoint(star, t);
            StreamGeometry trail = new StreamGeometry();
            using (StreamGeometryContext path = trail.Open())
            {
                path.BeginFigure(tail, false, false);
                for (int j = 1; j <= 6; j++)
                    path.LineTo(StarPoint(star, t - lag * (1 - j / 6.0)), true, true);
            }
            LinearGradientBrush brush = new LinearGradientBrush();
            brush.MappingMode = BrushMappingMode.Absolute;
            brush.StartPoint = tail;
            brush.EndPoint = head;
            brush.GradientStops.Add(new GradientStop(Rgb(0xc6b4ff, 0), 0));
            brush.GradientStops.Add(new GradientStop(Rgb(0xc6b4ff, alpha * 0x80 / 255.0), 0.65));
            brush.GradientStops.Add(new GradientStop(Rgb(0xf6eeff, alpha), 1));
            Pen pen = new Pen(brush, star.Size * unit);
            pen.LineJoin = PenLineJoin.Round;
            dc.DrawGeometry(null, pen, trail);
            dc.DrawEllipse(new SolidColorBrush(Rgb(0xfff5e6, alpha)), null, head, star.Size * unit, star.Size * unit);
        }
    }

    private void DrawDisk(DrawingContext dc, Point hole, double t, double pull, double diskPull, double visible)
    {
        // Batch the 240 arcs into one geometry per color/width pair.
        StreamGeometry[] arcs = new StreamGeometry[4];
        StreamGeometryContext[] paths = new StreamGeometryContext[4];
        for (int k = 0; k < 4; k++)
        {
            arcs[k] = new StreamGeometry();
            paths[k] = arcs[k].Open();
        }
        double span = 0.12 + pull * 0.6;
        for (int i = 0; i < 240; i++)
        {
            double orbit = (51 + (i % 48) * 3.5) * (1 - diskPull) * unit;
            if (orbit < 0.2)
                continue;
            double start = i * 2.399 + t * (1 + (i % 5) * 0.15) + diskPull * 5;
            StreamGeometryContext path = paths[(i % 3 == 0 ? 2 : 0) + (i % 4 == 0 ? 1 : 0)];
            path.BeginFigure(new Point(orbit * Math.Cos(start), orbit * 0.3 * Math.Sin(start)), false, false);
            path.ArcTo(new Point(orbit * Math.Cos(start + span), orbit * 0.3 * Math.Sin(start + span)),
                new Size(orbit, orbit * 0.3), 0, false, SweepDirection.Clockwise, true, false);
        }
        for (int k = 0; k < 4; k++)
            paths[k].Close();

        Matrix matrix = Matrix.Identity;
        matrix.Rotate(-0.2 * 180 / Math.PI);
        matrix.Translate(hole.X, hole.Y);
        dc.PushTransform(new MatrixTransform(matrix));
        for (int k = 0; k < 4; k++)
        {
            Color color = k < 2 ? Rgb(0xffc486, visible * 0xc0 / 255.0) : Rgb(0xa9adf0, visible * 0x90 / 255.0);
            dc.DrawGeometry(null, new Pen(new SolidColorBrush(color), (k % 2 == 1 ? 2.2 : 1.2) * unit), arcs[k]);
        }
        dc.Pop();
    }

    // Cold-blue supernova, in 1200x675 mock units around the focus center.
    private void DrawSupernova(DrawingContext dc, double t)
    {
        const int Hot = 0xf1f7ff, Mid = 0x8fc8ff, Deep = 0x4b3dff, Ray = 0xbfe3ff;
        double p = t - Expand, span = Black - Expand;
        double fade = 1 - Ease(Clamp((p - span * 0.55) / (span * 0.45)));
        double kick = Math.Exp(-p * 7);
        double zoom = 1 + 0.08 * Math.Exp(-p * 9);
        double coverUnits = cover / unit;
        Point origin = new Point(0, 0);

        using (DrawingContext lc = light.Open())
        {
            Matrix matrix = Matrix.Identity;
            matrix.Scale(unit * zoom, unit * zoom);
            matrix.Translate(center.X + 16 * unit * kick * Math.Sin(p * 83), center.Y + 16 * unit * kick * Math.Sin(p * 101 + 1));
            lc.PushTransform(new MatrixTransform(matrix));

            // Brush opacity instead of PushOpacity avoids an offscreen layer per element.
            double hazeR = coverUnits * 1.1;
            double hazeAlpha = 0.55 * Clamp(p / 0.1) * Math.Exp(-p * 1.6) * fade;
            if (hazeAlpha > 0.002)
                lc.DrawEllipse(Radial(hazeR, 0, new[] { 0, 0.5, 1 }, new[] { Rgb(Mid, 1), Rgb(Deep, 1), Rgb(Deep, 0) }, hazeAlpha), null, origin, hazeR, hazeR);

            double coreR = 30 + coverUnits * 1.1 * (1 - Math.Exp(-p * 16));
            double coreAlpha = Math.Exp(-p * 6) * fade;
            if (coreAlpha > 0.002)
                lc.DrawEllipse(Radial(coreR, 0, new[] { 0, 0.2, 0.5, 1 }, new[] { Rgb(0xffffff, 1), Rgb(Hot, 1), Rgb(Mid, 1), Rgb(Mid, 0) }, coreAlpha), null, origin, coreR, coreR);

            double waveR = coverUnits * 1.15 * (1 - Math.Exp(-p * 5.5));
            double band = 40 + 160 * Clamp(p / 0.5);
            double outer = waveR + 6;
            double waveAlpha = Math.Pow(1 - Clamp(p / (span * 0.8)), 1.5) * fade;
            if (waveAlpha > 0.002)
                lc.DrawEllipse(Radial(outer, Math.Max(0, waveR - band), new[] { 0, 0.55, 0.85, 0.96, 1 },
                    new[] { Rgb(Deep, 0), Rgb(Deep, 0x66 / 255.0), Rgb(Mid, 1), Rgb(0xffffff, 1), Rgb(0xffffff, 0) }, waveAlpha), null, origin, outer, outer);

            double travel = 1 - Math.Exp(-p * 4), speed = 4 * Math.Exp(-p * 4);
            double ejectaAlpha = Clamp(1 - p / (span * 0.9)) * fade;
            if (ejectaAlpha > 0.002)
                DrawEjecta(lc, travel, speed, kick, ejectaAlpha);

            double flareAlpha = Math.Exp(-p * 3.2) * fade;
            double length = 1200 * (0.4 + 1.2 * (1 - Math.Exp(-p * 10)));
            LinearGradientBrush streak = new LinearGradientBrush();
            streak.MappingMode = BrushMappingMode.Absolute;
            streak.StartPoint = new Point(-length, 0);
            streak.EndPoint = new Point(length, 0);
            streak.GradientStops.Add(new GradientStop(Rgb(Ray, 0), 0));
            streak.GradientStops.Add(new GradientStop(Rgb(Ray, 0.5), 0.35));
            streak.GradientStops.Add(new GradientStop(Rgb(0xffffff, 1), 0.5));
            streak.GradientStops.Add(new GradientStop(Rgb(Ray, 0.5), 0.65));
            streak.GradientStops.Add(new GradientStop(Rgb(Ray, 0), 1));
            streak.Opacity = flareAlpha;
            streak.Freeze();
            if (flareAlpha > 0.002)
                lc.DrawEllipse(streak, null, origin, length, 2.5 + 4 * kick);

            foreach (SupernovaRay ray in supernovaRays)
            {
                double angle = ray.Angle + p * 0.25;
                double reach = ray.Length * (0.5 + (1 - Math.Exp(-p * 8)));
                double cx = Math.Cos(angle), cy = Math.Sin(angle);
                LinearGradientBrush brush = new LinearGradientBrush(Rgb(Hot, 1), Rgb(Hot, 0), origin, new Point(cx * reach, cy * reach));
                brush.MappingMode = BrushMappingMode.Absolute;
                brush.Opacity = flareAlpha * 0.7;
                brush.Freeze();
                StreamGeometry wedge = new StreamGeometry();
                using (StreamGeometryContext path = wedge.Open())
                {
                    path.BeginFigure(new Point(-cy * ray.Width, cx * ray.Width), true, true);
                    path.LineTo(new Point(cx * reach, cy * reach), false, false);
                    path.LineTo(new Point(cy * ray.Width, -cx * ray.Width), false, false);
                }
                wedge.Freeze();
                lc.DrawGeometry(brush, null, wedge);
            }
            lc.Pop();
        }
        bloom.Draw(dc, (1.5 * Math.Exp(-p * 3) + 0.3) * fade);
        dc.DrawDrawing(light);
    }

    private void DrawEjecta(DrawingContext dc, double travel, double speed, double kick, double alpha)
    {
        // Batch the 260 streaks by tint and width band.
        int[] tints = { 0xa9adf0, 0x8fc8ff, 0xffffff };
        StreamGeometry[] lines = new StreamGeometry[9];
        StreamGeometryContext[] paths = new StreamGeometryContext[9];
        for (int k = 0; k < 9; k++)
        {
            lines[k] = new StreamGeometry();
            paths[k] = lines[k].Open();
        }
        for (int i = 0; i < ejecta.Length; i++)
        {
            Ejecta bit = ejecta[i];
            double d = bit.Reach * travel;
            double tail = Math.Max(0, d - bit.Reach * speed * 0.07 - 8);
            double c = Math.Cos(bit.Angle), s = Math.Sin(bit.Angle);
            StreamGeometryContext path = paths[(i % 3) * 3 + Math.Min(2, (int)((bit.Size - 0.6) / 0.6))];
            path.BeginFigure(new Point(c * tail, s * tail), false, false);
            path.LineTo(new Point(c * d, s * d), true, false);
        }
        for (int k = 0; k < 9; k++)
        {
            paths[k].Close();
            lines[k].Freeze();
            Pen pen = new Pen(new SolidColorBrush(Rgb(tints[k / 3], alpha)), (0.9 + (k % 3) * 0.6) * (1 + kick));
            pen.StartLineCap = PenLineCap.Round;
            pen.EndLineCap = PenLineCap.Round;
            pen.Freeze();
            dc.DrawGeometry(null, pen, lines[k]);
        }
    }

    // Canvas radial gradients start at an inner radius; WPF gradients start at the center.
    private static RadialGradientBrush Radial(double radius, double innerRadius, double[] offsets, Color[] colors, double opacity)
    {
        RadialGradientBrush brush = new RadialGradientBrush();
        brush.MappingMode = BrushMappingMode.Absolute;
        brush.Center = new Point(0, 0);
        brush.GradientOrigin = new Point(0, 0);
        brush.RadiusX = radius;
        brush.RadiusY = radius;
        double start = radius > 0 ? innerRadius / radius : 0;
        if (start > 0)
            brush.GradientStops.Add(new GradientStop(colors[0], 0));
        for (int i = 0; i < offsets.Length; i++)
            brush.GradientStops.Add(new GradientStop(colors[i], start + offsets[i] * (1 - start)));
        brush.Opacity = opacity;
        brush.Freeze();
        return brush;
    }

    private void DrawImpact(DrawingContext dc, double t)
    {
        bool inverted = t >= Impact + 0.05 && t < Impact + 0.1;
        Brush gray = new SolidColorBrush(Color.FromRgb(0x8a, 0x8a, 0x8a));
        Brush foreground = inverted ? gray : Brushes.Black;
        dc.DrawRectangle(inverted ? Brushes.Black : gray, null, bounds);
        dc.PushTransform(FlareTransform(unit));
        dc.DrawGeometry(foreground, null, flare);
        dc.Pop();
        dc.DrawGeometry(foreground, null, streaks);
    }

    private void DrawGolden(DrawingContext dc, double t)
    {
        double progress = Clamp((t - Golden) / (Expand - Golden));
        double alpha = 1 - Ease(progress);
        double scale = unit * (1 + progress * 0.2);
        using (DrawingContext lc = light.Open())
        {
            lc.PushTransform(FlareTransform(scale));
            lc.DrawGeometry(new SolidColorBrush(Rgb(0xeed058, alpha)), null, flare);
            lc.Pop();
            lc.PushTransform(FlareTransform(scale * 0.6));
            lc.DrawGeometry(new SolidColorBrush(Rgb(0xf8f0ce, alpha)), null, flare);
            lc.Pop();
        }
        bloom.Draw(dc, 1.6 * (1 - progress));
        dc.DrawDrawing(light);
    }

    private Transform FlareTransform(double scale)
    {
        Matrix matrix = Matrix.Identity;
        matrix.Scale(scale, scale);
        matrix.Translate(center.X, center.Y);
        return new MatrixTransform(matrix);
    }

    private static Geometry CreateFlare()
    {
        StreamGeometry geometry = new StreamGeometry();
        using (StreamGeometryContext path = geometry.Open())
        {
            path.BeginFigure(new Point(0, -270), true, true);
            path.BezierTo(new Point(4, -85), new Point(3, -28), new Point(13, -6), true, false);
            path.BezierTo(new Point(35, -2), new Point(160, -1.5), new Point(330, 0), true, false);
            path.BezierTo(new Point(160, 1.5), new Point(35, 2), new Point(13, 6), true, false);
            path.BezierTo(new Point(3, 28), new Point(4, 85), new Point(0, 270), true, false);
            path.BezierTo(new Point(-4, 85), new Point(-3, 28), new Point(-13, 6), true, false);
            path.BezierTo(new Point(-35, 2), new Point(-160, 1.5), new Point(-330, 0), true, false);
            path.BezierTo(new Point(-160, -1.5), new Point(-35, -2), new Point(-13, -6), true, false);
            path.BezierTo(new Point(-3, -28), new Point(-4, -85), new Point(0, -270), true, false);
        }
        geometry.Freeze();
        return geometry;
    }

    private static Geometry CreateStreaks(IList<Int32Rect> monitors)
    {
        StreamGeometry geometry = new StreamGeometry();
        using (StreamGeometryContext path = geometry.Open())
        {
            foreach (Int32Rect monitor in monitors)
            {
                double scale = Math.Min(monitor.Width / 1200.0, monitor.Height / 675.0);
                double middle = monitor.Y + monitor.Height / 2.0;
                for (int side = 0; side < 2; side++)
                {
                    double x = side == 0 ? monitor.X : monitor.X + monitor.Width;
                    double direction = side == 0 ? 1 : -1;
                    for (int i = 0; i < 28; i++)
                    {
                        double y = monitor.Y + 15 * scale + (monitor.Height - 30 * scale) * (i + 0.5) / 28;
                        double length = (70 + Fraction(Math.Sin(i * 19.7 + side * 11) * 17391.71) * 180) * scale;
                        path.BeginFigure(new Point(x, y - 1.5 * scale), true, true);
                        path.LineTo(new Point(x + direction * length, y + (middle - y) * 0.2), false, false);
                        path.LineTo(new Point(x, y + 1.5 * scale), false, false);
                    }
                }
            }
        }
        geometry.Freeze();
        return geometry;
    }

    private static Vector HoleOffset(double t, double clock)
    {
        double stop = Impact - 0.1;
        double amplitude = 2.5 * Math.Pow(Clamp(t / stop), 1.4) * (1 - Ease(Clamp((t - (stop - 0.15)) / 0.15)));
        return new Vector(
            amplitude * (0.65 * Math.Sin(clock * 61) + 0.35 * Math.Sin(clock * 97)),
            amplitude * (0.65 * Math.Sin(clock * 73 + 0.8) + 0.35 * Math.Sin(clock * 109)));
    }

    private static Color Rgb(int rgb, double alpha)
    {
        return Color.FromArgb((byte)Math.Round(255 * Clamp(alpha)), (byte)(rgb >> 16), (byte)(rgb >> 8), (byte)rgb);
    }

    internal static double Clamp(double value)
    {
        return Math.Max(0, Math.Min(1, value));
    }

    private static double Ease(double value)
    {
        return value * value * (3 - 2 * value);
    }

    private static double Fraction(double value)
    {
        return value - Math.Floor(value);
    }
}

// Matches the mock's bloom: rasterize the light layer at low resolution, blur, and add it back.
internal sealed class Bloom
{
    private readonly DrawingVisual visual = new DrawingVisual();
    private readonly RenderTargetBitmap target;
    private readonly WriteableBitmap near;
    private readonly WriteableBitmap far;
    private readonly byte[] source;
    private readonly byte[] nearPixels;
    private readonly byte[] farSource;
    private readonly byte[] farPixels;
    private readonly byte[] scratch;
    private readonly int[] columnSums;
    private readonly int width;
    private readonly int height;
    private readonly int farWidth;
    private readonly int farHeight;
    private readonly int[] nearRadii;
    private readonly int[] farRadii;
    private readonly Rect nearRect;
    private readonly Rect farRect;

    public Bloom(System.Windows.Media.Drawing light, double sceneWidth, double sceneHeight, double unit)
    {
        double scale = Math.Min(0.25, Math.Sqrt(110000 / (sceneWidth * sceneHeight)));
        width = Math.Max(2, (int)Math.Ceiling(sceneWidth * scale));
        height = Math.Max(2, (int)Math.Ceiling(sceneHeight * scale));
        farWidth = (width + 1) / 2;
        farHeight = (height + 1) / 2;
        using (DrawingContext dc = visual.RenderOpen())
        {
            dc.PushTransform(new ScaleTransform(scale, scale));
            dc.DrawDrawing(light);
            dc.Pop();
        }
        target = new RenderTargetBitmap(width, height, 96, 96, PixelFormats.Pbgra32);
        near = new WriteableBitmap(width, height, 96, 96, PixelFormats.Pbgra32, null);
        far = new WriteableBitmap(farWidth, farHeight, 96, 96, PixelFormats.Pbgra32, null);
        source = new byte[width * height * 4];
        nearPixels = new byte[source.Length];
        scratch = new byte[source.Length];
        columnSums = new int[width * 4];
        farSource = new byte[farWidth * farHeight * 4];
        farPixels = new byte[farSource.Length];
        nearRadii = BoxRadii(15 * unit * scale);
        farRadii = BoxRadii(36 * unit * scale / 2);
        nearRect = new Rect(0, 0, width / scale, height / scale);
        farRect = new Rect(0, 0, farWidth * 2 / scale, farHeight * 2 / scale);
    }

    public void Draw(DrawingContext dc, double strength)
    {
        if (strength <= 0.001)
            return;
        target.Clear();
        target.Render(visual);
        target.CopyPixels(source, width * 4, 0);
        Blur(source, nearPixels, width, height, nearRadii);
        Downsample();
        Blur(farSource, farPixels, farWidth, farHeight, farRadii);
        Write(far, farPixels, farWidth, farHeight, Math.Min(1, strength * 0.55));
        Write(near, nearPixels, width, height, Math.Min(1, strength * 0.85));
        dc.DrawImage(far, farRect);
        dc.DrawImage(near, nearRect);
    }

    private void Downsample()
    {
        for (int y = 0; y < farHeight; y++)
        {
            for (int x = 0; x < farWidth; x++)
            {
                for (int c = 0; c < 3; c++)
                {
                    int sum = 0, count = 0;
                    for (int dy = 0; dy < 2; dy++)
                    {
                        int sy = y * 2 + dy;
                        if (sy >= height)
                            continue;
                        for (int dx = 0; dx < 2; dx++)
                        {
                            int sx = x * 2 + dx;
                            if (sx >= width)
                                continue;
                            sum += source[(sy * width + sx) * 4 + c];
                            count++;
                        }
                    }
                    farSource[(y * farWidth + x) * 4 + c] = (byte)(sum / count);
                }
            }
        }
    }

    // Three box blurs approximate a Gaussian at constant cost per pixel.
    private void Blur(byte[] input, byte[] output, int w, int h, int[] radii)
    {
        Buffer.BlockCopy(input, 0, output, 0, w * h * 4);
        foreach (int radius in radii)
        {
            if (radius <= 0)
                continue;
            BoxHorizontal(output, scratch, w, h, radius);
            BoxVertical(scratch, output, w, h, radius);
        }
    }

    // Sums are scaled by a floored 16.16 reciprocal, so a full window still rounds to 255.
    private static void BoxHorizontal(byte[] input, byte[] output, int w, int h, int r)
    {
        int inverse = 65536 / (2 * r + 1);
        System.Threading.Tasks.Parallel.For(0, h, delegate(int y)
        {
            int row = y * w * 4;
            int b = 0, g = 0, red = 0;
            for (int x = 0; x <= r && x < w; x++)
            {
                int i = row + x * 4;
                b += input[i];
                g += input[i + 1];
                red += input[i + 2];
            }
            for (int x = 0; x < w; x++)
            {
                int o = row + x * 4;
                output[o] = (byte)((b * inverse + 32768) >> 16);
                output[o + 1] = (byte)((g * inverse + 32768) >> 16);
                output[o + 2] = (byte)((red * inverse + 32768) >> 16);
                int add = x + r + 1;
                int remove = x - r;
                if (add < w)
                {
                    int i = row + add * 4;
                    b += input[i];
                    g += input[i + 1];
                    red += input[i + 2];
                }
                if (remove >= 0)
                {
                    int i = row + remove * 4;
                    b -= input[i];
                    g -= input[i + 1];
                    red -= input[i + 2];
                }
            }
        });
    }

    // Walks rows with one running sum per column byte to stay cache-friendly; workers own column bands.
    private void BoxVertical(byte[] input, byte[] output, int w, int h, int r)
    {
        int inverse = 65536 / (2 * r + 1);
        int stride = w * 4;
        int[] sums = columnSums;
        int bands = Math.Max(1, Math.Min(Environment.ProcessorCount, stride / 64));
        System.Threading.Tasks.Parallel.For(0, bands, delegate(int band)
        {
            int first = stride * band / bands;
            int last = stride * (band + 1) / bands;
            Array.Clear(sums, first, last - first);
            for (int y = 0; y <= r && y < h; y++)
            {
                int row = y * stride;
                for (int i = first; i < last; i++)
                    sums[i] += input[row + i];
            }
            for (int y = 0; y < h; y++)
            {
                int row = y * stride;
                for (int i = first; i < last; i++)
                    output[row + i] = (byte)((sums[i] * inverse + 32768) >> 16);
                int add = (y + r + 1) * stride;
                int remove = (y - r) * stride;
                if (y + r + 1 < h && y - r >= 0)
                {
                    for (int i = first; i < last; i++)
                        sums[i] += input[add + i] - input[remove + i];
                }
                else if (y + r + 1 < h)
                {
                    for (int i = first; i < last; i++)
                        sums[i] += input[add + i];
                }
                else if (y - r >= 0)
                {
                    for (int i = first; i < last; i++)
                        sums[i] -= input[remove + i];
                }
            }
        });
    }

    private static int[] BoxRadii(double sigma)
    {
        double ideal = Math.Sqrt(4 * sigma * sigma + 1);
        int lower = (int)Math.Floor(ideal);
        if (lower % 2 == 0)
            lower--;
        int upper = lower + 2;
        int count = (int)Math.Round((12 * sigma * sigma - 3 * lower * lower - 12 * lower - 9) / (-4.0 * lower - 4));
        int[] radii = new int[3];
        for (int i = 0; i < 3; i++)
            radii[i] = ((i < count ? lower : upper) - 1) / 2;
        return radii;
    }

    // Alpha follows the brightest channel, so the blend behaves like the mock's screen mode.
    private static void Write(WriteableBitmap bitmap, byte[] pixels, int w, int h, double strength)
    {
        int factor = (int)(strength * 256);
        for (int i = 0; i < pixels.Length; i += 4)
        {
            int b = pixels[i] * factor >> 8;
            int g = pixels[i + 1] * factor >> 8;
            int r = pixels[i + 2] * factor >> 8;
            pixels[i] = (byte)b;
            pixels[i + 1] = (byte)g;
            pixels[i + 2] = (byte)r;
            pixels[i + 3] = (byte)Math.Max(b, Math.Max(g, r));
        }
        bitmap.WritePixels(new Int32Rect(0, 0, w, h), pixels, w * 4, 0);
    }
}

internal sealed class SceneElement : FrameworkElement
{
    private readonly SingularityScene scene;
    public double Time;

    public SceneElement(SingularityScene scene)
    {
        this.scene = scene;
        RenderOptions.SetBitmapScalingMode(this, BitmapScalingMode.HighQuality);
    }

    protected override void OnRender(DrawingContext dc)
    {
        PresentationSource source = PresentationSource.FromVisual(this);
        Matrix device = source != null && source.CompositionTarget != null
            ? source.CompositionTarget.TransformFromDevice
            : Matrix.Identity;
        // Scene coordinates are physical pixels relative to the virtual desktop.
        dc.PushTransform(new MatrixTransform(device));
        scene.Render(dc, Time);
        dc.Pop();
    }
}

internal sealed class SingularityWindow : Window
{
    private readonly SingularityScene scene;
    private readonly SceneElement element;
    private readonly Drawing.Rectangle screen;
    private readonly bool preview;
    private readonly Stopwatch clock = new Stopwatch();
    private bool rendering;
    private bool done;

    public int ExitCode { get; private set; }

    [DllImport("user32.dll")]
    private static extern bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int width, int height, uint flags);

    public SingularityWindow(SingularityScene scene, Drawing.Rectangle screen, bool preview)
    {
        this.scene = scene;
        this.screen = screen;
        this.preview = preview;
        element = new SceneElement(scene);
        Content = element;
        WindowStyle = WindowStyle.None;
        ResizeMode = ResizeMode.NoResize;
        WindowStartupLocation = WindowStartupLocation.Manual;
        ShowInTaskbar = false;
        Topmost = true;
        Background = Brushes.Black;
        Cursor = Cursors.None;

        SourceInitialized += delegate
        {
            HwndSource source = (HwndSource)PresentationSource.FromVisual(this);
            source.AddHook(WndProc);
            Place(source.Handle);
        };
        Loaded += delegate { Place(new WindowInteropHelper(this).Handle); };
        ContentRendered += delegate
        {
            Activate();
            scene.Warm();
            clock.Start();
            CompositionTarget.Rendering += OnFrame;
            rendering = true;
        };
        PreviewKeyDown += delegate(object sender, KeyEventArgs e)
        {
            if (e.Key == Key.Escape)
                Cancel();
        };
        Closing += delegate
        {
            if (!done)
            {
                done = true;
                ExitCode = 2;
            }
        };
        Closed += delegate
        {
            if (rendering)
                CompositionTarget.Rendering -= OnFrame;
        };
        Dispatcher.UnhandledException += delegate(object sender, System.Windows.Threading.DispatcherUnhandledExceptionEventArgs e)
        {
            e.Handled = true;
            Fail(e.Exception);
        };
    }

    private void Place(IntPtr handle)
    {
        SetWindowPos(handle, new IntPtr(-1), screen.X, screen.Y, screen.Width, screen.Height, 0x0010);
    }

    private IntPtr WndProc(IntPtr window, int message, IntPtr wParam, IntPtr lParam, ref bool handled)
    {
        // Keep one window spanning every monitor; WPF would otherwise resize it on WM_DPICHANGED.
        if (message == 0x02E0)
            handled = true;
        return IntPtr.Zero;
    }

    private void OnFrame(object sender, EventArgs e)
    {
        if (done)
            return;
        try
        {
            double t = clock.Elapsed.TotalSeconds;
            element.Time = Math.Min(t, scene.Duration);
            element.InvalidateVisual();
            if (t >= scene.Duration)
                Complete();
        }
        catch (Exception ex)
        {
            Fail(ex);
        }
    }

    private void Cancel()
    {
        if (done)
            return;
        done = true;
        ExitCode = 2;
        Console.WriteLine("Shutdown canceled.");
        Close();
    }

    private void Complete()
    {
        if (preview)
        {
            done = true;
            Console.WriteLine("Preview complete; shutdown was not dispatched.");
            Close();
            return;
        }

        string executable = System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), "shutdown.exe");
        ProcessStartInfo start = new ProcessStartInfo(executable, "/s /t 0");
        start.UseShellExecute = false;
        start.CreateNoWindow = true;
        using (Process process = Process.Start(start))
        {
            if (process == null || !process.WaitForExit(3000))
                throw new InvalidOperationException("The shutdown command did not finish starting.");
            if (process.ExitCode != 0)
                throw new InvalidOperationException("shutdown.exe exited with code " + process.ExitCode + ".");
        }
        done = true;
        if (rendering)
        {
            CompositionTarget.Rendering -= OnFrame;
            rendering = false;
        }
        // Hold the final black frame so the desktop does not reappear while Windows begins shutting down.
        System.Windows.Threading.DispatcherTimer hold = new System.Windows.Threading.DispatcherTimer();
        hold.Interval = TimeSpan.FromSeconds(3);
        hold.Tick += delegate
        {
            hold.Stop();
            Close();
        };
        hold.Start();
    }

    private void Fail(Exception ex)
    {
        if (done)
            return;
        done = true;
        ExitCode = 1;
        Console.Error.WriteLine("Shutdown animation failed: " + ex.Message);
        Close();
    }
}
'@

    if (-not ('SingularityShutdown' -as [type])) {
        $references = [AppDomain]::CurrentDomain.GetAssemblies() |
            Where-Object { $_.GetName().Name -in $assemblies } |
            ForEach-Object Location
        $loaded = $false
        # Compiling takes seconds under Windows PowerShell, so reuse a build keyed by source hash.
        if ($env:LOCALAPPDATA) {
            try {
                $sha = [System.Security.Cryptography.SHA256]::Create()
                try {
                    $hash = -join ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($overlaySource))[0..7] | ForEach-Object { $_.ToString('x2') })
                }
                finally {
                    $sha.Dispose()
                }
                $cacheDirectory = Join-Path $env:LOCALAPPDATA 'singularity-shutdown'
                $assemblyPath = Join-Path $cacheDirectory "SingularityShutdown-$hash.dll"
                if (-not (Test-Path -LiteralPath $assemblyPath)) {
                    $null = New-Item -ItemType Directory -Path $cacheDirectory -Force
                    Get-ChildItem -LiteralPath $cacheDirectory -Filter 'SingularityShutdown-*.dll' |
                        Remove-Item -Force -ErrorAction SilentlyContinue
                    $buildPath = Join-Path $cacheDirectory "build-$PID.dll"
                    Add-Type -TypeDefinition $overlaySource -ReferencedAssemblies $references -OutputAssembly $buildPath -OutputType Library
                    Move-Item -LiteralPath $buildPath -Destination $assemblyPath -Force
                }
                Add-Type -LiteralPath $assemblyPath
                $loaded = $true
            }
            catch {
                $loaded = $false
            }
        }
        if (-not $loaded) {
            Add-Type -TypeDefinition $overlaySource -ReferencedAssemblies $references
        }
    }

    exit ([SingularityShutdown]::Run([bool]$Preview))
}
catch {
    [Console]::Error.WriteLine("Shutdown animation failed: $($_.Exception.Message)")
    exit 1
}
