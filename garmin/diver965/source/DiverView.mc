import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

//! Analog diver face for the Forerunner 965 (454 x 454 AMOLED).
//! The dial is drawn once into a buffer; every update only copies it and adds
//! two numbers, the battery level and three hands. No objects are created for drawing in onUpdate.
class DiverView extends WatchUi.WatchFace {
    // Exact RGB565 values: the 65 536-colour display shows them unchanged
    private const LUME = 0xEFE7CE;
    private const METAL = 0xADAEAD;
    private const WHITE = 0xEFEFEF;
    private const DIM = 0x848684;
    private const FAINT = 0x393C39;
    private const AOD_HAND = 0xBDB6A5;
    private const AOD_MARK = 0x8C8A7B;

    private const SIZE = 454;
    private const C = 227.0; // the centre lies between pixels 226 and 227
    private const RAD = Math.PI / 180.0;

    private const HOUR_LEN = 106.0;
    private const MIN_LEN = 164.0;

    // Always-on: the whole picture moves by whole pixels every minute.
    // The cycle was searched so that lit pixels are released as soon as possible.
    private const SHIFT_X = [7, -7, 1, 7, 3, -2, 5, 1, -1, -5] as Array<Number>;
    private const SHIFT_Y = [2, 6, 1, -7, 7, -7, 1, 1, 7, -4] as Array<Number>;

    private var _dial as BufferedBitmap?;
    private var _valueFont as FontType = Graphics.FONT_XTINY;
    private var _labelFont as FontType = Graphics.FONT_XTINY;
    private var _bezelFont as FontType = Graphics.FONT_XTINY;

    private var _sleeping as Boolean = false;
    private var _dataMinute as Number = -1;
    private var _steps as String = "--";
    private var _calories as String = "--";
    private var _batteryPx as Float = 42.0; // filled height of the 6 o'clock marker, 0 to 42 px

    // Reused polygon buffers
    private var _quad as Array<Point2D> = [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0], [0.0, 0.0]] as Array<Point2D>;
    private var _pent as Array<Point2D> = [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0], [0.0, 0.0], [0.0, 0.0]] as Array<Point2D>;
    private var _tri as Array<Point2D> = [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0]] as Array<Point2D>;

    // Direction and origin used by the drawing helpers
    private var _sin as Float = 0.0;
    private var _cos as Float = 1.0;
    private var _cx as Float = C;
    private var _cy as Float = C;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Dc) as Void {
        _valueFont = WatchUi.loadResource(Rez.Fonts.Value) as FontType;
        _labelFont = WatchUi.loadResource(Rez.Fonts.Label) as FontType;
        _bezelFont = WatchUi.loadResource(Rez.Fonts.Bezel) as FontType;
    }

    function onShow() as Void {
        _dataMinute = -1;
    }

    function onEnterSleep() as Void {
        _sleeping = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _sleeping = false;
        _dataMinute = -1;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        var time = System.getClockTime();
        if (_sleeping) {
            drawAlwaysOn(dc, time.hour, time.min);
        } else {
            drawActive(dc, time.hour, time.min, time.sec);
        }
    }

    // ---- Active mode ----------------------------------------------------

    private function drawActive(dc as Dc, hour as Number, min as Number, sec as Number) as Void {
        _cx = C;
        _cy = C;
        dc.setAntiAlias(true);

        if (_dial == null) {
            _dial = createDial();
        }
        var dial = _dial;
        if (dial != null) {
            dc.drawBitmap(0, 0, dial);
        } else {
            drawDial(dc); // no memory for the buffer: draw directly
        }

        if (min != _dataMinute) {
            readData();
            _dataMinute = min;
        }
        var center = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(138, 215, _valueFont, _steps, center);
        dc.drawText(316, 215, _valueFont, _calories, center);

        // The 6 o'clock marker is the battery: full = whole marker, it empties from the top
        if (_batteryPx > 0.0) {
            aim(180.0);
            dc.setColor(LUME, Graphics.COLOR_TRANSPARENT);
            bar(dc, 162.0 - _batteryPx, 162.0, 8.0);
        }

        drawHand(dc, (hour % 12) * 30.0 + min * 0.5, HOUR_LEN, 8.0);
        drawHand(dc, min * 6.0 + sec * 0.1, MIN_LEN, 6.5);

        // Seconds hand and hub
        aim(sec * 6.0);
        dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
        bar(dc, -38.0, 170.0, 1.0);
        dot(dc, 122.0, 9);
        dc.setColor(LUME, Graphics.COLOR_TRANSPARENT);
        dot(dc, 122.0, 7);
        dc.setColor(METAL, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(C, C, 9);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(C, C, 3);
    }

    private function drawHand(dc as Dc, angle as Float, len as Float, half as Float) as Void {
        aim(angle);
        // Black edge separates the hand from whatever is under it
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        bar(dc, 0.0, 32.0, 5.5);
        blade(dc, 27.5, len + 5.0, half + 2.5);
        dc.setColor(METAL, Graphics.COLOR_TRANSPARENT);
        bar(dc, 0.0, 32.0, 3.0);
        blade(dc, 30.0, len, half);
        dc.setColor(LUME, Graphics.COLOR_TRANSPARENT);
        blade(dc, 33.0, len - 5.0, half - 2.0);
    }

    //! Steps, calories and battery; a missing count is shown as "--"
    private function readData() as Void {
        var info = ActivityMonitor.getInfo();
        _steps = format(info.steps);
        _calories = format(info.calories);
        // Whole pixels keep the edge of the level sharp
        _batteryPx = Math.round(System.getSystemStats().battery * 0.42).toFloat();
    }

    private function format(value as Number?) as String {
        if (value == null) {
            return "--";
        }
        if (value < 1000) {
            return value.toString();
        }
        return (value / 1000).toString() + " " + (value % 1000).format("%03d");
    }

    // ---- Dial (drawn once) ----------------------------------------------

    private function createDial() as BufferedBitmap? {
        try {
            var bitmap = Graphics.createBufferedBitmap({ :width => SIZE, :height => SIZE }).get();
            if (bitmap instanceof Graphics.BufferedBitmap) {
                var dc = bitmap.getDc();
                dc.setAntiAlias(true);
                drawDial(dc);
                return bitmap;
            }
        } catch (e) {
            System.println("Dial buffer: " + e.getErrorMessage());
        }
        return null;
    }

    private function drawDial(dc as Dc) as Void {
        var center = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        for (var i = 0; i < 60; i++) {
            aim(i * 6.0);
            if (i % 5 != 0) {
                dc.setColor(DIM, Graphics.COLOR_TRANSPARENT);
                bar(dc, 201.0, 212.0, 1.0); // bezel
                bar(dc, 174.0, 182.0, 1.0); // dial
            } else {
                dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
                bar(dc, 172.0, 182.0, 2.0);
                if (i % 10 != 0) {
                    bar(dc, 196.0, 217.0, 2.5);
                } else if (i != 0) {
                    // Numerals are pre-rotated glyphs, placed on whole pixels
                    dc.drawText(Math.round(C + 207.0 * _sin).toNumber() - 22,
                        Math.round(C - 207.0 * _cos).toNumber() - 22,
                        _bezelFont, (i / 10).toString(), Graphics.TEXT_JUSTIFY_LEFT);
                }
            }
        }

        // Bezel marker at 12 and the line between bezel and dial
        aim(0.0);
        dc.setColor(METAL, Graphics.COLOR_TRANSPARENT);
        wedge(dc, 193.0, 221.0, 17.0);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dot(dc, 211.0, 8);
        dc.setColor(LUME, Graphics.COLOR_TRANSPARENT);
        dot(dc, 211.0, 6);
        dc.setColor(FAINT, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawCircle(C, C, 188);

        // Hour markers: metal edge first, lume on top
        for (var h = 0; h < 12; h++) {
            aim(h * 30.0);
            for (var layer = 0; layer < 2; layer++) {
                dc.setColor(layer == 0 ? METAL : LUME, Graphics.COLOR_TRANSPARENT);
                var inset = layer * 2.0;
                if (h == 0) {
                    wedge(dc, 116.0 + layer * 6.0, 164.0 - inset, 22.0 - layer * 3.8);
                } else if (h == 6) {
                    // Only the frame, the battery level is drawn in drawActive
                    if (layer == 1) {
                        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
                    }
                    bar(dc, 118.0 + inset, 164.0 - inset, 10.0 - inset);
                } else if (h % 3 == 0) {
                    bar(dc, 146.0 + inset, 164.0 - inset, 6.0 - inset);
                } else {
                    dot(dc, 148.0, 15 - layer * 2);
                }
            }
        }

        dc.setColor(METAL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(139, 245, _labelFont, "KROKY", center);
        dc.drawText(317, 245, _labelFont, "KCAL", center);
    }

    // ---- Always-on mode -------------------------------------------------

    private function drawAlwaysOn(dc as Dc, hour as Number, min as Number) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        if (System.getDisplayMode() == System.DISPLAY_MODE_OFF) {
            return;
        }
        dc.setAntiAlias(true);
        _cx = C + SHIFT_X[min % 10];
        _cy = C + SHIFT_Y[min % 10];

        dc.setColor(AOD_MARK, Graphics.COLOR_TRANSPARENT);
        for (var h = 1; h < 12; h++) {
            aim(h * 30.0);
            if (h == 6) {
                bar(dc, 140.0, 158.0, 1.5);
            } else {
                dot(dc, 152.0, 3);
            }
        }
        aim(0.0);
        wedge(dc, 131.0, 161.0, 14.0);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        wedge(dc, 136.0, 159.0, 10.7);

        outlineHand(dc, (hour % 12) * 30.0 + min * 0.5, HOUR_LEN, 7.0);
        outlineHand(dc, min * 6.0, MIN_LEN, 6.0);
    }

    //! 2 px outline of a hand, black inside
    private function outlineHand(dc as Dc, angle as Float, len as Float, half as Float) as Void {
        aim(angle);
        dc.setColor(AOD_HAND, Graphics.COLOR_TRANSPARENT);
        blade(dc, 35.0, len + 1.0, half + 1.0);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        blade(dc, 37.0, len - 3.0, half - 1.0);
    }

    // ---- Helpers: shapes along the current direction ----------------------

    private function aim(degrees as Float) as Void {
        _sin = Math.sin(degrees * RAD).toFloat();
        _cos = Math.cos(degrees * RAD).toFloat();
    }

    //! Point at distance r from the centre, moved sideways by o
    private function put(points as Array<Point2D>, i as Number, r as Float, o as Float) as Void {
        var p = points[i];
        p[0] = _cx + r * _sin + o * _cos;
        p[1] = _cy - r * _cos + o * _sin;
    }

    private function bar(dc as Dc, r0 as Float, r1 as Float, half as Float) as Void {
        put(_quad, 0, r0, -half);
        put(_quad, 1, r1, -half);
        put(_quad, 2, r1, half);
        put(_quad, 3, r0, half);
        dc.fillPolygon(_quad);
    }

    //! Baton with a pointed tip
    private function blade(dc as Dc, r0 as Float, r1 as Float, half as Float) as Void {
        var shoulder = r1 - half * 2.2;
        put(_pent, 0, r0, -half);
        put(_pent, 1, shoulder, -half);
        put(_pent, 2, r1, 0.0);
        put(_pent, 3, shoulder, half);
        put(_pent, 4, r0, half);
        dc.fillPolygon(_pent);
    }

    //! Triangle pointing to the centre
    private function wedge(dc as Dc, tip as Float, base as Float, half as Float) as Void {
        put(_tri, 0, tip, 0.0);
        put(_tri, 1, base, -half);
        put(_tri, 2, base, half);
        dc.fillPolygon(_tri);
    }

    private function dot(dc as Dc, r as Float, radius as Number) as Void {
        dc.fillCircle(_cx + r * _sin, _cy - r * _cos, radius);
    }
}
