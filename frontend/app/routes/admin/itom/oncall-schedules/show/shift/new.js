import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { set } from '@ember/object';
import { ROSTER_TYPE_MAP } from 'freshservice/constants/admin/itom/shift';

export default class NewOncallShiftRoute extends Route {
	@service flashMessages;
	@service currentAccount;
	@service store;
	@service router;
	@service dateTimeFormats;

	model() {    
		const schedule = this.modelFor('admin.itom.oncall-schedules.show');

		const shift = this.store.createRecord('shift', {
			schedule: schedule
		});
		
		const rostersList = [];
		for(let key in ROSTER_TYPE_MAP) {
			rostersList.push(this.store.createRecord('roster', { rosterType: ROSTER_TYPE_MAP[key] }));
		}
		
		shift.rosters.pushObjects(rostersList);
		set(shift, 'timezone', this.dateTimeFormats.currentUser.timeZone);
		
		return shift;
	}
}