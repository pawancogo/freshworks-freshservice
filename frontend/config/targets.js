'use strict';

const browsers = [
  'last 2 Chrome versions',
  'last 2 Firefox versions',
  'last 2 Safari versions'
];

console.log('Ember Environment - EMBER_ENV : ', process.env.EMBER_ENV);
console.log('Stack Environment - STACK_ENV : ', process.env.STACK_ENV);

// const isCI = !!process.env.CI;
// const isProduction = process.env.EMBER_ENV === 'production';

// if (isCI || isProduction) {
//   browsers.push('ie 11');
// }

module.exports = {
  browsers
};
