import {
  create
} from 'ember-cli-page-object';

const dataAwaiter = {
	scope: '.data-awaiter-status-container',
	description: {
		scope: '.data-awaiter-description'
	},
	tryAgain: {
		scope: '.data-awaiter-try-again-btn'
	}
};

export default create({
	scope: '.payload-input-container',
	mode: {
		auto: {
			scope: 'input[value="auto"]'
		},
		manual: {
			scope: 'input[value="manual"]'
		}
	},
	retry: {
		scope: '.payload-input-retry-btn'
	},
	textarea: {
		scope: 'textarea'
	},
	from: {
		scope: '.email-sample-from input'
	},
	subject: {
		scope: '.email-sample-subject input'
	},
	error: {
		scope: '.form-field--errors'
	},
	dataAwaiter
});
