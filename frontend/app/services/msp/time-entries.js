import Service, { inject as service } from '@ember/service';

export default class MSPTimeEntriesService extends Service {
	@service currentUser;
	@service currentAccount;

	getTimeEntryPermissions(permissions, parentModel) {
		const timeEntriesPermission = {
			...permissions,
			scopedView: this.currentUser.hasScopedAbilities(
				['view_time_entries'],
				parentModel
			),
			scopedEdit: this.currentUser.hasScopedAbilities(
				['edit_time_entries'],
				parentModel
			),
		};

		return timeEntriesPermission;
	}
}
