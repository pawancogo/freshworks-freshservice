import { create, collection } from 'ember-cli-page-object';

const pagination = {
	scope: '.pagination-nav',
	previous: {
		scope: 'button[data-test-id="previous-btn"]'
	},
	next: {
		scope: 'button[data-test-id="next-btn"]'
	},
	page: collection('ul li .pagination__page')
};

export default create({
	items: collection('.alert-integration-accordion'),
	addMToolBtn: {
		scope: '.btn-add-mtool-dd button:first-child'
	},
	mToolOptions: collection('[data-test-id="dd-add-existing-mtool-li"]'),
	pagination,
	addIntegration: {
		scope: '[data-test-id="add-existing-mtool-btn"]'
	}
});
