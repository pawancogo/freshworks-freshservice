import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { URLS } from 'freshservice/constants/app-constants';
export default class ModuleAmsServicesOncallNowMembersComponent extends Component {
	@service('oncall-schedule') oncallScheduleService;
	@service intl;

	@tracked rosterTypeOncallMembers = {};

	@task(function* () {
		if (this.args.group_id) {
			yield this.oncallScheduleService
				.getOncallNowRosterMembers(this.args.group_id)
				.then((data) => {
					this.rosterTypeOncallMembers = data;
				});
		}
	}) loadOncallNowMembers;

	@action
	getUserUrl(id) {
		return this.intl.formatMessage(URLS.USER_PROFILE_URL, {user: id});
	}

	@action
	didInsert() {
		this.loadOncallNowMembers.perform();
	}

	@action
	changeGroup(group) {
		this.args.group = group;
	}
}
