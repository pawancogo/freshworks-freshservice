
import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { set } from '@ember/object';
import moment from 'moment';
import { timeZoneMap } from 'freshservice/constants/date-time';
import { getOffset } from 'freshservice/utils/default-offset-date';

const DATETIME_FORMAT = 'YYYY-MM-DDTHH:mm:00.000';
export default class OncallShiftCloneRoute extends Route {
	
	@service currentAccount;
	@service intl;
	@service router;
	@service('oncall-schedule') oncallScheduleService;
	
	async model(params) {
		const shift = this.store.peekRecord('shift', params.shift_id);
		const schedule = this.modelFor('admin.itom.oncall-schedules.show');
		
		const modelCopy = await shift.copy(true, {
			overwrite: {
				name: `${this.intl.t('fs.common.copy_of')} ${shift.name}`,
				schedule: schedule
			},
			relationships: {
				rosters: {
					deep: true,
				},
				escalation_path: {
					deep: true,
					overwrite: {
						_id: null
					}
				}
			}
		});
		
		const tempRosters = this.oncallScheduleService.buildShiftRoster(modelCopy);
		set(modelCopy, 'rosters', tempRosters);
		
		const offset = getOffset(timeZoneMap[shift.timezone]);
		if(moment(shift.startDate).isAfter(moment())) {
			modelCopy.startDate = moment.tz(shift.startDate, timeZoneMap[shift.timezone]).utcOffset(offset).locale('en').format(DATETIME_FORMAT)
		} else {
			const startDateTime = moment.tz(modelCopy.startDate, timeZoneMap[modelCopy.timezone]).utcOffset(offset).locale('en').format(DATETIME_FORMAT);
			//For clone shift,date will be current date and time will be copied from the original shift.
			modelCopy.startDate = `${moment().format('YYYY-MM-DD')}T${startDateTime.split('T')[1]}`;
		}
		
		if(shift.endDate) {
			if(moment(shift.endDate).isBefore(moment())) {
				modelCopy.endDate = null; // if end date is past then set to null
			} else {
				const endDateTime = moment.tz(modelCopy.endDate, timeZoneMap[modelCopy.timezone]).utcOffset(offset).locale('en').format(DATETIME_FORMAT);
				modelCopy.endDate = `${moment(endDateTime).format('YYYY-MM-DD')}T${endDateTime.split('T')[1]}`;
			}
		}
		
		return modelCopy;
	}
}