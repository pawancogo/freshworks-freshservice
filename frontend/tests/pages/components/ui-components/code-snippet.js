import {
  text
} from 'ember-cli-page-object';

export default {
  header: {
		scope: '.code-snippet-header',
		title: text('.bold'),
		copyBtn: {
			scope: '.copy-btn'
		}
	},
	body: {
		scope: '.code-snippet-body'
	}
};
