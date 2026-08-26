import Component from '@glimmer/component';

import { A } from '@ember/array';
import { inject as service } from '@ember/service';

export default class ModuleCalendarCalendarTypeSwitcherComponent extends Component {
	@service currentUser;
	@service currentAccount;

	get selectedCalendar() {
		return this.calendarTypes.findBy('id', this.args.calendarType);
	}

	get hasOncallCalendarAccess() {
		return this.currentAccount.hasFeature('oncall_scheduling') && this.currentUser.isAgent &&
			(!this.currentUser.isBusinessAgent);
	}

	get calendarTypes() {
		return A([
			{
				id: 'work',
				path: 'calendar.work',
				label: 'fs.calendar.types.work',
				isEmberRoute: true,
				hasAccess: true,
			},
			{
				id: 'oncall',
				path: '/itil/calendar?type=oncall',
				label: 'fs.calendar.types.oncall',
				hasAccess: this.hasOncallCalendarAccess
			}
		]);
	}
}
