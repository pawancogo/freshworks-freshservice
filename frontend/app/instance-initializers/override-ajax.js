import fetch from 'fetch';
/* eslint-disable no-unused-vars */
/* eslint-disable no-undef */
export function initialize() {
	define('ember-ajax/utils/ajax', ['exports', 'ember', 'ember-ajax/utils/ajax'], function (exports, Ember) {
		exports['default'] = fetch;
	});
}

export default {
  name: 'override-ajax',
  after: 'performance-mark-for-boot',
  initialize
};