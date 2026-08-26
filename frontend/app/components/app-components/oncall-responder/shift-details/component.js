import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { ON_CALL_RESPONDER_STATUS } from 'freshservice/constants/admin/itom/oncall-schedules';

export default class ModuleTicketsDetailsTabsOncallDetailsShiftsComponent extends Component {
	@service store;
	@service intl;

	@reads('args.model') model;

	oncallResponderStatus = ON_CALL_RESPONDER_STATUS;

	get shiftListObjectDetails() {
		let shiftsNameList = this.model?.shifts?.length
				? this.model.shifts.map((shift) => shift.name)
				: [],
			shiftsName = shiftsNameList.join(),
			shiftName = '';

		const oncallGroup = this.model?.group_id
			? this.store.peekRecord('group', this.model.group_id)
			: '';

		if (shiftsNameList.length) {
			shiftName = shiftsNameList[0];
		} else if (
			oncallGroup?.name &&
			this.model?.status.id !== this.oncallResponderStatus.NO_MATCHING_EP_FOUND
		) {
			shiftName = `${this.intl.t(
				'fs.tickets.oncall_details.no_ongoing_shift'
			)}!`;
		}

		let additionalShiftsNameList = shiftsNameList.slice(1),
			noOfAdditionalShifts = additionalShiftsNameList.length;

		return {
			shiftsNameList,
			shiftsName,
			shiftName,
			additionalShiftsNameList,
			noOfAdditionalShifts,
		};
	}
}
