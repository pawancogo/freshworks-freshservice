'use strict';
/* eslint-disable node/no-extraneous-require */

const stringUtil = require('ember-cli-string-utils');
const inflector = require('inflection');

module.exports = {
  description: 'Generates documentation for utils and services..',

  fileMapTokens(options) {

    let filePathMap = {
      'util': 'utils/stories',
      'service': 'services/stories'
    };

    return {
      __collection__() {
        return filePathMap[options.locals.type];
      }
    };
  },

  locals(options) {
    options.type = options.type || 'service';
    options.storyContainer = stringUtil.capitalize(inflector.pluralize(options.type));
    
    return options;
  },

  afterInstall() {
    console.log('Please use the above generated file to start with your stories, kindly ensure that your stories cover all scenarios and are in production standard.')
  }
};
