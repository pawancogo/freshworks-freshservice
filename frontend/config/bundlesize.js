'use strict';

const styleConfig = require('./style-config');


/*
Limit increment rule:
  - (< 100kb) - increment by 10kb and round off to nearest multiple of 10
  - (100kb - 500kb) - increment by 25kb and round off to nearest multiple of 25
  - (500kb - 1000kb) - increment by 50kb and round off to nearest multiple of 50
  - (> 1000kb) - increment by 100kb and round off to nearest multiple of 100
  - Each change in limit should be logged in bundle-size-change.log
*/
module.exports = {
  app: {
    "vendor.js": {
      pattern: 'assets/vendor-*.js',
      limit: '900KB',
      compression: 'brotli'
    },
    "freshservice.js": {
      pattern: 'assets/freshservice-*.js',
      limit: '2MB',
      compression: 'brotli'
    },
    "vendor.css": {
      pattern: 'assets/vendor-*.css',
      limit: '50KB',
      compression: 'brotli'
    },
    "inline-svg": {
      pattern: 'assets/inline-svg/**/*.svg',
      limit: '350KB',
      compression: 'brotli'
    },
    "lazy-loaded-files": {
      pattern: 'assets/fs-chunk-*.js',
      limit: '750KB',
      compression: 'brotli'
    },

    ...styleConfig.getBundleSizeConfig()
  }
};
