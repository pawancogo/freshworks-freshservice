import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
export default class ScheduleRoute extends Route {

	@service('oncall-schedule') scheduleService; 
	
	model() {
		return this.scheduleService.fetchScheduleList.perform(1, 30);	
	}

}