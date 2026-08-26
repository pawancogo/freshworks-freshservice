import ApplicationAdapter from './application';

export default class DayPassAdapter extends ApplicationAdapter {

	urlForQuery() {
		return `${this.host}/admin/day-passes/activities`;
	}
}
