import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class TestPeriodUsersComponent extends Component {

	
	/** Translations */
	tKeyBase = 'fs.servicebot.controlled_rollout.users_list';
	tKeys = {
		heading: `${this.tKeyBase}.heading`,
		edit: `${this.tKeyBase}.edit`,
		exceptionTitle: `${this.tKeyBase}.exception_title`,
		exceptionDescription: `${this.tKeyBase}.exception_description`,
		getStarted: `${this.tKeyBase}.get_started`,
	};

	/** OUTPUT: Edit button click -> Open modal from parent to edit users list */
	@action onEditUsers() {
		this.args.onEditUsers?.();
	}

	/** OUTPUT: Get started button click -> Open modal to add test users */
	@action onAddUsers() {
		this.args.onAddUsers?.();
	}
}
