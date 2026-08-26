'use strict';
/* eslint-disable node/no-extraneous-require */

const stringUtil = require('ember-cli-string-utils');

module.exports = {
  description: 'Generates component story..',

  fileMapTokens(options) {

    return {
      __collection__() {
        return `components/${options.dasherizedModuleName}`
      },
      __name__() {
        let name = options.dasherizedModuleName,
            paths =  name.split('/');

        return paths[paths.length-1];
      }
    };
  },

  locals(options) {
    options.componentName = options.entity.name.split('/').map(text => stringUtil.classify(text)).join('');
    options.title = stringUtil.capitalize(options.entity.name.split('/').pop().replace(/-/g,' '));
    return options;
  },

  afterInstall() {
    console.log('Please use the above generated file to start with your stories, kindly ensure that your stories cover all scenarios and are in production standard.')
  }
};
