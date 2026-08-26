import Route from '@ember/routing/route';
export default class CalendarIndexRoute extends Route {
	redirect() {
		this.transitionTo('calendar.work');
	}
}
