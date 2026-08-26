const CONFIG = require('./svgo-config');
module.exports = function() {
  let ENV = {
    marketplaceFreshParentUrl: 'https://static.freshdev.io/fdk/2.0/assets/fresh_parent.js',
    reactAssetUrl: 'https://assets18.freshservice.com',
    vueAssetUrl: 'https://itam-assets.freshservice.com/spa_assets',
    OPTIONS: {
      fingerprint: {
        prepend: 'https://assets17.freshservice.com/'
      },
      autoImport: {
        publicAssetURL: 'https://assets17.freshservice.com/a/assets'
      },
      svgJar: {
        optimizer: {
          plugins: CONFIG
        }
      },
      intl: {
        silent: true /* Stop polluting console with intl warnings ! */
      }
    }
  };

  return ENV;
};
