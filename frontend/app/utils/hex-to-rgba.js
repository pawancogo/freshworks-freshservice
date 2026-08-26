// export default function hexToRgba(color, opacity = 1) {
//   let hexColors = color.replace('#', '').split('');
//   if (hexColors.length == 3) {
//     hexColors = [hexColors[0], hexColors[0], hexColors[1], hexColors[1], hexColors[2], hexColors[2]];
//   }
//   let hexColor = `0x${hexColors.join('')}`;
//   let red = (hexColor >> 16) & 255;
//   let green = (hexColor >> 8) & 255;
//   let blue = hexColor & 255;
//   return `rgba(${red},${green},${blue}, ${opacity})`;
// }
