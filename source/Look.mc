import Toybox.Lang;

// The colours, in three sets: AMOLED screens (360 pixels and up) show dark tones; the MIP screens of other round watches have
// 64 colours, where dark tones would turn black; the Forerunner 55 (208 pixels) has only 8.
class Look {

    var amoled as Boolean;
    var few as Boolean; // 8 colours
    var text as Number;
    var soft as Number;
    var dim as Number;
    var gold as Number;
    var red as Number;
    var green as Number;
    var row as Number; // behind the chosen row
    var button as Number;
    var empty as Number; // a place without a number; on MIP screens the lines between the places

    // The colour of 2, 4, 8 ... Beyond the last one they start again at the third.
    private const AMOLED_TILES = [0x44557C, 0x2C6FC4, 0x159A9C, 0x2FA84F, 0xA6CE39, 0xFFCF33, 0xF78B1F, 0xEC5030, 0xD9256B, 0x9A3FE0, 0xFFFFFF, 0x7CEBFF, 0xFF8FD0] as Array<Number>;
    private const MIP_TILES = [0x5555AA, 0x0055FF, 0x00AAAA, 0x00AA00, 0xAAFF00, 0xFFFF00, 0xFFAA00, 0xFF5500, 0xFF0055, 0xAA00FF, 0xFFFFFF, 0x55FFFF, 0xFFAAFF] as Array<Number>;
    private const FEW_TILES = [0x0000FF, 0x00FFFF, 0x00FF00, 0xFFFF00, 0xFF0000, 0xFF00FF, 0xFFFFFF] as Array<Number>;

    function initialize(width as Number) {
        amoled = width >= 360;
        few = width == 208;
        text = 0xFFFFFF;
        soft = pick(0xA9B2C3, 0xAAAAAA, 0xFFFFFF);
        dim = pick(0x4A5163, 0x555555, 0x0000FF);
        gold = pick(0xFFCF33, 0xFFAA00, 0xFFFF00);
        red = pick(0xFF4B4B, 0xFF5555, 0xFF0000);
        green = pick(0x7ED957, 0x55FF55, 0x00FF00);
        row = pick(0x26304A, 0x555555, 0x0000FF);
        button = pick(0x2C6FC4, 0x0055FF, 0x0000FF);
        empty = pick(0x191C26, 0x555555, 0x0000FF);
    }

    // The colour for this watch: AMOLED, 64 colours or 8.
    function pick(rich as Number, mip as Number, eight as Number) as Number {
        return amoled ? rich : (few ? eight : mip);
    }

    function tile(value as Number) as Number {
        var tiles = amoled ? AMOLED_TILES : (few ? FEW_TILES : MIP_TILES);
        var i = value - 1;
        while (i >= tiles.size()) {
            i -= tiles.size() - 2;
        }
        return tiles[i < 0 ? 0 : i];
    }

    // Black or white, whichever is easier to read on this colour.
    function on(color as Number) as Number {
        var light = ((color >> 16) & 0xFF) * 30 + ((color >> 8) & 0xFF) * 59 + (color & 0xFF) * 11;
        return light > 14500 ? 0x000000 : 0xFFFFFF;
    }
}
