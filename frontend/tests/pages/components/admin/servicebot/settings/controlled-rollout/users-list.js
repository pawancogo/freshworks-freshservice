import { create, clickable, text } from 'ember-cli-page-object';

export default create({
	editButtonClick: clickable('.testperiod-users-edit-button'),
	exception: {
		title: text('.setup-user-card .heading'),
		desc: text('.setup-user-card .sub-details'),
		getStartButtonClick: clickable('.configure-testuser-button'),
	},
});
