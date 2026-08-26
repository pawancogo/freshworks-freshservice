import {
	clickable,
	collection,
	create,
	fillable,
	isVisible,
} from 'ember-cli-page-object';

export default create({
	scope: '.testmode-users-search',
	inputBox: {
		scope: '.ember-power-select-trigger-multiple-input',
		fill: fillable(),
	},
	options: collection('.ember-power-select-option', {
		clickOption: clickable(),
	}),
	sections: collection('.testmode-options-section'),
	selectedUsers: collection('.ember-power-select-multiple-option', {
		deleteUser: clickable('.ember-power-select-multiple-remove-btn')
	}),
	maxUsersErrorVisible: isVisible('.testmode-maxusers-error'),
});
