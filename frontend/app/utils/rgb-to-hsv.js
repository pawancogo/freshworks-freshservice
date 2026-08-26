/*import hexToRgba from 'freshservice/utils/hex-to-rgba';

export default function rgbToHsv(colour, isRaw) {
    let rgb = hexToRgba(colour);
    let rgbArray = rgb.split('(')[1].split(',');
    let [red, green, blue] = rgbArray;
    red /= 255, green /= 255, blue /= 255;

    let max = Math.max(red, green, blue);
    let min = Math.min(red, green, blue);
    let hue = max;
    let saturation = max;
    let value = max;

    let diff = max - min;
    saturation = max == 0 ? 0 : diff / max;

    switch (max) {
        case min:
            hue = 0;
            break;
        case red:
            hue = (green - blue) / diff + (green < blue ? 6 : 0);
            break;
        case green:
            hue = (blue - red) / diff + 2;
            break;
        case blue:
            hue = (red - green) / diff + 4;
            break;
    }

    hue /= 6;

    return isRaw ? [hue, saturation, value] : value;
}*/
