// separate config for CI Linting so that we enforce lint only on changed lines in CI but will show the errors for all lines in the file in local
'use strict';

module.exports = {
  extends: [
    'eslint:recommended',
    'plugin:ember/recommended',
    'plugin:compat/recommended',
    'plugin:diff/diff'
  ]
};
