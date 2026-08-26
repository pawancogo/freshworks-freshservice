import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

export default class TestPeriodUsersSearchComponent extends Component {
	/** Services */
	@service fetch;
	@service intl;

	/** Inputs */
	maxUsers = this.args.maxUsers || 20;
	onUserSelect = this.args.onUserSelect || (() => null);
	@tracked selectUsersCount = this.args.selectedUsers?.length || 0;

	/** Component vars */
	fetchAgentsRequestersUrl = `/search/autocomplete/all_users`; // To fetch agents & requesters in single list
	@tracked showMaxLimitError = false;

	constructor() {
		super(...arguments);
		this.selectUsersForYourTestGroup = this.args.selectedUsers;
	}

	get showUserLimitError() {
		return this.args.isValidated && (this.showMaxLimitError || this.selectUsersCount === 0);
	}

	get userLimitErrorMessages() {
		return this.showMaxLimitError ?
			this.intl.t(this.tKeys.maxLenError) :
			this.intl.t('fs.validation.required');
	}

	/** Translations */
	tKeyBase = 'fs.servicebot.controlled_rollout.users_list';
	tKeys = {
		maxLenError: `${this.tKeyBase}.limit_breach_error_msg`,
	};

	/** UTIL: Returns true, if selected options > maxUsers limit */
	maxLimitExceeded(addedOptions = 0) {
		return addedOptions.length > this.maxUsers;
	}

	@action onUpdate(model, propertyName, value) {
		set(model, propertyName, value);

		this.showMaxLimitError = this.maxLimitExceeded(value);
		this.selectUsersCount = value.length;
		this.onUserSelect(value);
	}
}
