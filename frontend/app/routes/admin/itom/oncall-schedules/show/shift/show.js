import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import moment from 'moment';
import { timeZoneMap } from 'freshservice/constants/date-time';
import { getOffset } from 'freshservice/utils/default-offset-date';

const DATETIME_FORMAT = 'YYYY-MM-DDTHH:mm:00.000';
export default class OncallShiftEditRoute extends Route {
	@service store;
	@service flashMessages;
	@service currentAccount;
	@service router;
	@service('oncall-schedule') oncallScheduleService;

	model(params) {
		const shift = this.store.peekRecord('shift', params.shift_id);
		const tempRosters = this.oncallScheduleService.buildShiftRoster(shift);
		set(shift, 'rosters', tempRosters);
		
		const offset = getOffset(timeZoneMap[shift.timezone]);
		if(shift.endDate) {
			shift.endDate = moment.tz(shift.endDate, timeZoneMap[shift.timezone]).utcOffset(offset).locale('en').format(DATETIME_FORMAT);
		}
		shift.startDate = moment.tz(shift.startDate, timeZoneMap[shift.timezone]).utcOffset(offset).locale('en').format(DATETIME_FORMAT);
		
		return shift;
	}
	
	@action
	willTransition() {
		// Check if shift model or any nested rosters/members have changes
		const hasNestedChanges = this.currentModel.rosters.any((roster) => {
			return roster.hasDirtyAttributes || 
				roster.members.any((member) => member.hasDirtyAttributes);
		});
		
		if (this.currentModel.hasDirtyAttributes || hasNestedChanges) {
			// Rollback all nested changes
			this.currentModel.rosters.forEach((roster) => {
				roster?.members.forEach((member) => member?.rollbackAttributes());
				roster?.rollbackAttributes();
			});
			this.currentModel.rollbackAttributes();
		}
		this.currentModel.rosters.forEach((roster)=>{
			roster.shiftEventOverrides = [];
		});
		return true;
	}
}
