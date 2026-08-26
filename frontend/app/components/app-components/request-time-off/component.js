import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import EmberObject from '@ember/object';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import { getOwner } from '@ember/application';
import { validator, buildValidations } from 'ember-cp-validations';
import { task } from 'ember-concurrency';
import { STATUS_OBJ } from 'freshservice/constants/app-components/request-time-off';
import { timeZone } from 'freshservice/constants/date-time';
import { isPresent } from '@ember/utils';
export default class RequestTimeOffComponent extends Component {
	@tracked showForm;
	@tracked formModel;
	@tracked rtoList;
	@tracked showConfirmationModal = false;
	@tracked editItem;
	@tracked reqTimeZone;

	@service fetch;
	@service dateTimeFormats;
	@service intl;
	@service currentAccount;
	@service currentUser;
	@service moment;
	@service flashMessages;
	@service('agents-groups') agentsGroupsService;

	dateFormat = helpdeskDateFormats[this.currentAccount.dateFormat];
	timeFormat = this.currentUser.userData.time_format;
	deleteItem;

	dateTimeFieldOptions = {
		dateFormat: this.dateFormat,
		placeholder: {
			date: this.intl.t('fs.common.placeholders.date'),
			time: this.intl.t('fs.common.placeholders.time')
		},
		minDate: this.moment.moment().add(-1, 'days'),
		allowClear: true,
		twentyFourHrFormat: this.timeFormat === '24h',
		step: '00:15'
	};

	constructor() {
		super(...arguments);
		this.loadRequestTimeOff.perform();
		this.createFormModel();
	}

	applyValidations() {
		let validationJson = {
			from: validator('presence', {
				messageKey: 'fs.validation.required',
				presence: true
			}),
			to: validator('presence', {
				messageKey: 'fs.validation.required',
				presence: true
			})
		};
		if (isPresent(this.formModel.to) && isPresent(this.formModel.from)) {
			validationJson = {
				...validationJson,
				from: validator('iso-date', {
					before: this.formModel.to,
					precision: 'time'
				}),
				to: validator('iso-date', {
					after: this.formModel.from,
					precision: 'time'
				})
			};
		}
		if (this.formModel.isReqFor) {
			validationJson.reqFor = validator('presence', true);
		}
		const validations = buildValidations(validationJson);
		this.formModel.reopen(validations);
	}

	createFormModel(obj = {}) {
		this.formModel = EmberObject.extend(obj).create(
			getOwner(this).ownerInjection()
		);
	}

	get modalTitle() {
		if (this.showForm) {
			if (this.editItem) {
				return 'fs.request_time_off.edit_form_header';
			}

			return 'fs.request_time_off.add_form_header';
		}
		return 'fs.request_time_off.out_of_office';
	}

	get listLoading() {
		return (
			this.loadRequestTimeOff.isRunning || this.agentsGroupsService.isRunning
		);
	}

	get timeZoneMap() {
		const map = {};
		timeZone.forEach((item) => {
			map[item.value] = item.name;
		});
		return map;
	}

	get agentList() {
		return this.agentsGroupsService.agents.filter(
			(agent) => +agent.id !== this.currentUser.userId && agent.deleted === false
		);
	}

	get showNewBtn() {
		return !this.showForm && this.rtoList?.length > 0;
	}

	get hideReqFor() {
		return this.editItem || this.currentUser.privileges.indexOf('request_for_absence_for_someone_else') < 0;
	}

	@action
	toggleForm() {
		this.showForm = !this.showForm;
	}

	@action
	updateFields(model, property, value) {
		set(model, property, value);
		if(property === 'from' && !this.formModel.to) {
			const toDate =  this.moment.moment(this.formModel.from).set({hours: 23, minutes: 30});
			set(model, 'to', toDate);
		}
	}

	preparePayload(model) {
		const payload = {
			start_date: model.from,
			end_date: model.to,
			user_id: model.isReqFor ? +model.reqFor.id : undefined,
		};
		return payload;
	}

	resetFormValues() {
		this.createFormModel();
		this.editItem = null;
		this.showForm = false;
	}

	getStatus(startDate, endDate) {
		const currentDate = this.moment.moment();
		if (currentDate.isBefore(startDate)) {
			return STATUS_OBJ.upcoming;
		} else if (currentDate.isAfter(endDate)) {
			return STATUS_OBJ.past;
		} else {
			return STATUS_OBJ.inProgress;
		}
	}

	get formattedList() {
		const dateFormat =
			this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt'];
		return this.rtoList?.map((item) => ({
			...item,
			startDate: this.moment.moment(item.start_date).format(dateFormat),
			endDate: this.moment.moment(item.end_date).format(dateFormat),
			statusObj: this.getStatus(item.start_date, item.end_date),
		}));
	}

	get fromFieldDisabled() {
		return this.editItem?.statusObj?.name === STATUS_OBJ.inProgress.name;
	}

	@action
	showActionBtn(item) {
		return (
			item.statusObj.name === STATUS_OBJ.upcoming.name ||
			item.statusObj.name === STATUS_OBJ.inProgress.name
		);
	}

	@action
	showDltBtn(item) {
		return item.statusObj.name === STATUS_OBJ.upcoming.name;
	}

	@(task(function* (model) {
		this.applyValidations();
		const { validations } = yield model.validate();
		if (validations.isValid) {
			const payload = this.preparePayload(model);
			const url = this.editItem
				? `time-off/requests/${this.formModel.id}`
				: 'time-off/requests';
			yield this.fetch
				.request(url, {
					method: this.editItem ? 'PUT' : 'POST',
					body: payload,
				})
				.then(() => {
					this.showForm = false;
					this.flashMessages.success(
						this.intl.t(
							this.editItem
								? 'fs.request_time_off.edit_success_msg'
								: 'fs.request_time_off.add_success_msg'
						)
					);
					this.resetFormValues();
					this.loadRequestTimeOff.perform();
				})
				.catch((err) => {
					const msg = err.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
					this.flashMessages.danger(msg);
				});
		}
	}).drop())
	saveForm;

	@(task(function* () {
		yield this.fetch
			.request('time-off/requests')
			.then((res) => {
				this.rtoList = res.time_off_requests;
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			});
	}).drop())
	loadRequestTimeOff;

	@action
	toggleDeleteModal(item) {
		this.showConfirmationModal = !this.showConfirmationModal;
		if (item?.id) {
			this.deleteItem = item;
		}
	}

	@action
	onDeleteConfirm() {
		this.fetch
			.request(`time-off/requests/${this.deleteItem.id}`, {
				method: 'DELETE',
			})
			.then(() => {
				this.toggleDeleteModal();
				this.flashMessages.success(
					this.intl.t('fs.request_time_off.dlt_success_msg')
				);
				this.loadRequestTimeOff.perform();
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			});
	}

	@action
	onEditClick(item) {
		const obj = {
			id: item.id,
			from: this.moment.moment(item.start_date).toISOString(),
			to: this.moment.moment(item.end_date).toISOString(),
			isReqFor: item.user_id ? true : false,
			reqFor: null,
		};
		this.createFormModel(obj);
		this.editItem = item;
		this.showForm = true;
	}

	@action
	onCancelForm() {
		this.resetFormValues();
	}

	@action
	updateReqFor(obj, prop, val) {
		this.reqTimeZone = '';
		set(this.formModel, 'reqFor', val);
		if (
			this.formModel.reqFor?.timeZone &&
			this.formModel.reqFor.timeZone !== this.currentUser.timeZone
		) {
			this.reqTimeZone = this.timeZoneMap[this.formModel.reqFor.timeZone];
		}
	}
}
