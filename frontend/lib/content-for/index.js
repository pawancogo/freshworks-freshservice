/* eslint-env node */
'use strict';
const fs = require('fs');
const path = require('path');
const uglify = require('uglify-js');

const contentForPath = {
	'stylesheet': 'lib/content-for/stylesheet.js',
	'script': 'lib/content-for/script.js'
};

const devContentPath = {
  'boot': 'lib/content-for/boot.js',
  'development': 'app/index-dev.html'
};

module.exports = {
  name: 'content-for',
  isDevelopingAddon() {
    return true;
  },

  renderMinifiedScriptTag(filePath) {
    let file = this._readFile(filePath);

    let js = uglify.minify(file);
    return `<script>${js.code}</script>`;
  },

  renderHTML(filePath) {
    return this._readFile(filePath);
  },

  contentFor(type, config, content) {
		let env = process.env.EMBER_ENV;
    let enviConfig = this._getEnvironmentOption(env);
    let renderInEmber = (env == "development" && enviConfig.APP.renderInEmber);

    let pathReferance = (renderInEmber) ? devContentPath : contentForPath;
    let filePath = pathReferance[type];

    if (type && filePath) {
      let extension = path.extname(filePath);

      switch (extension) {
        case '.js':
          return this.renderMinifiedScriptTag(filePath);
        // case '.css':
        //   return renderStyle(filePath);
        case '.html':
          return this.renderHTML(filePath);
      }
    }

    if (env === 'test' && type === 'config-module') {
      while(content.length) {
        content.pop();
      }
      // extend without jQuery.extend
      content.push(`
        var exports = {
          'default': ${JSON.stringify(config)}
        };
        exports.default = Object.assign(exports.default, window.envConfig || {});
        Object.defineProperty(exports, '__esModule', {value: true});
        return exports;
      `);
    }
  },

  _readFile(filePath) {
    if (!filePath) {
      return console.log(this.name + ' error: file path not defined');
    }

    let fullPath = path.join(this.project.root, filePath);

    try {
      return fs.readFileSync(fullPath, 'utf8');
    } catch(e){
      return console.log(this.name + ' error: file not found: ' + fullPath);
    }
  },
	// HACK: To get the environment config. this.project.config() is not working as expected.
	// Will be remove on the ember gets standalone APP.
	_getEnvironmentOption(env) {
		let config = { APP: {} };

		try {
			this.project.configCache.forEach((value, key) => {
				if(key.includes(env)) {
				  config = value;
				}
			});
		} catch (err) {
      console.error(err);
    }

		return config;
	}
};
