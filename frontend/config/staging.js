const CONFIG = require('./svgo-config');
module.exports = function() {
  let ENV = {
    marketplaceFreshParentUrl: 'https://static.freshcloud.io/fdk/2.0/assets/fresh_parent.js',
    reactAssetUrl: 'https://assets18.freshgenie.com',
    vueAssetUrl: 'https://itam-assets.freshgenie.com/spa_assets',
    OPTIONS: {
      fingerprint: {
        prepend: 'https://assets17.freshgenie.com/'
      },
      autoImport: {
        publicAssetURL: 'https://assets17.freshgenie.com/a/assets'
      },
      svgJar: {
        optimizer: {
          plugins: CONFIG
        }
      },
      sourcemaps: {
        enabled: true,
        extensions: ['js']
      },
      intl: {
        silent: true /* Stop pollute console with intl warnings ! */
      }
    }
  };

  return ENV;
};
