import { EP_ALL_SHIFTS_ID } from 'freshservice/constants/admin/itom/escalation-policy-form';

function createAllShiftModel(attrs) {
	const allShiftsRecord = this.store.peekRecord('shift', EP_ALL_SHIFTS_ID);
	if (!allShiftsRecord) {
		this.store.createRecord('shift', {
			id: EP_ALL_SHIFTS_ID,
			name: this.intl.t('fs.oncall_schedule.ep.all_shifts'),
			...attrs
		});
	}
}

function getAllShiftsModel() {
	return this.store.peekRecord('shift', EP_ALL_SHIFTS_ID);
}

function clearAllShiftModel() {
	const selectAllRecord = this.store.peekRecord('shift', EP_ALL_SHIFTS_ID);
	if (selectAllRecord) {
		selectAllRecord.unloadRecord();
	}
}

export {
	createAllShiftModel,
	getAllShiftsModel,
	clearAllShiftModel
}
