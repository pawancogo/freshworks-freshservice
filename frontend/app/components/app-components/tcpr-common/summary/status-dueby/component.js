import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { singularize } from 'ember-inflector';
import TimeUtil from 'freshservice/utils/time-util';
import { helpdeskTimeFormats } from 'freshservice/constants/date-time';
import { DATE_OPTIONS, TIME_OPTIONS } from 'freshservice/constants/app-components/date-form-options';
import {
	TIMER_CLOCK,
	CUSTOM_DATE_MENU_OPTIONS,
	CUSTOM_DATE_PICKER_TRANSLATIONS,
	MODULES_WITH_EDIT_DUEBY_IN_SUMMARY
} from 'freshservice/constants/app-components/summary-constants';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

export default class AppComponentsTcprCommonSummaryStatusDuebyComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service moment;
	@service currentUser;
	@service currentAccount;
	@service moduleFields;
	@service flashMessages;
	@service dateTimeFormats;
	@service marketplaceAdapter;

	get model() {
		return this.args.model;
	}

	get frDue() {
		return this.model.frDueBy;
	}

	get resolutionDue() {
		return this.model.currentDueBy ?? this.model.dueBy;
	}

	get stats() {
		return this.model.stats || null;
	}

	get firstResponseDue() {
		if (!this.stats?.first_responded_at && this.frDue)
			return this.frame_resp('frDue', this.frDue);
		return { show: false };
	}

	get responseDue() {
		if (this.resolutionDue) {
			return this.frame_resp('resolutionDue', this.resolutionDue);
		}
		return { show: false };
	}

	frame_resp(type, due) {
		let stateHash = type === 'frDue' ? this.frDueState : this.dueState;
		let svgName = `${TIMER_CLOCK}${stateHash.state}`;
		let time, text;
		// possible dead code as we have handled this with SlaPaused
		if(this.modelType === 'tickets' && type === 'resolutionDue' && !this.showEditDueByOption && this.stats) {
			time = this.timeFormat(this.stats?.status_updated_at);
			text = this.intl.t('fs.common.from').toLowerCase();
		} else {
			time = this.timeFormat(due);
			text = this.intl.t('fs.common.time_related_by');
		}
		return {
			show: true,
			time: time,
			text: text,
			state: stateHash.state,
			svgName: svgName,
			value: stateHash.dueValue,
		};
	}

	get frDueState() {
		return this.dueByStatus(this.frDue);
	}

	get dueState() {
		let resolutionDue, disabledDueBy;
		// possible dead code as we have handled this with SlaPaused
		if((this.modelType !== 'tickets') || this.showEditDueByOption || !this.stats) {
			resolutionDue = this.resolutionDue;
		} else {
			resolutionDue = this.stats?.status_updated_at;
			disabledDueBy = true;
		}
		return this.dueByStatus(resolutionDue, disabledDueBy);
	}

	get allowEditDueBy() {
		return (this.args.editPermission && !this.hideDueByWithMkp && this.showEditDueByOption);
	}

	get modelType() {
		return this.args.modelType;
	}

	get moduleSingularized() {
		return singularize(this.modelType);
	}

	get currentStatus() {
		let statusChoices;
		if(MODULES_WITH_EDIT_DUEBY_IN_SUMMARY.includes(this.modelType)) {
			statusChoices =  this.moduleFields[`${this.moduleSingularized}FormFieldHash`]?.status?.choices;
		}
		let currentStatus = statusChoices?.filter((status) => (status.id === this.model.summaryStatus.id))?.[0];
		
		if(currentStatus && ['changes', 'problems'].includes(this.modelType)) currentStatus.stop_sla_timer = (currentStatus.sla_timer === 'off');

		return currentStatus;
	}

	get showEditDueByOption() {
		if(this.modelType === 'problems' && !this.currentAccount.isProblemSlaPolicyEnabled) return false;
		if (this.currentStatus) {
			return !this.model.archived && !this.currentStatus.stop_sla_timer;
		}

		return false;
	}

	get showSlaPaused() {
		return this.currentStatus?.stop_sla_timer;
	}

	get slaPausedTime() {
		return {
			timeAgo: TimeUtil.getRelativeDateFromNow(this.stats?.stopped_since , this.moment),
			pausedAtTime: this.timeFormat(this.stats?.stopped_since)
		};
	}

	get hideDueByWithMkp() {
		return ((this.modelType === 'tickets') && (this.marketplaceAdapter.interfaceFormProperties.ticket[
			'dueDateEdit-hidden'
		]));
	}

	get isRTL() {
		return (this.currentUser.isRtl) ? 'right' : 'left';
	}

	get dateFormat() {
		return this.dateTimeFormats.getFormat['dateTimeAtWithoutDayFormattedAt'];
	}

	get dateTimeFieldOption() {
		let options = Object.assign({}, DATE_OPTIONS);

		let accountDateFormat = this.currentAccount.accountDateFormat;
		options['dateFormat'] = accountDateFormat;
		options['minDate'] = this.moment.moment(this.model.createdAt);
		options['dateMenuFormat'] = this.dateFormat;

		options['menuOptions'] = this.dateMenuList;
		options = { ...options, ...this.timeFieldOption };
		options['dateMenuFormat'] = this.dateFormat;

		options['translations'] = Object.assign({}, CUSTOM_DATE_PICKER_TRANSLATIONS);
		options['translations']['errorBanner'] = `fs.${this.modelType}.details.invalid_due_by`;
		options['triggerSvgName'] = 'date-menu-picker';
		options['triggerLabel'] = this.intl.t('fs.common.summary.change_due_by');
		options['isRtl'] = this.isRTL;
		options['calculatePosition'] = this.args.calculateDateMenuPosition;

		return options;
	}

	get	timeFieldOption() {
		let options = Object.assign({}, TIME_OPTIONS);
		options['twentyFourHrFormat'] = helpdeskTimeFormats[this.dateTimeFormats.currentUser.timeFormat];
		return options;
	}

	get dateMenuList() {
		return CUSTOM_DATE_MENU_OPTIONS(this.intl);
	}

	get displayFrDue() {
		return !this.args.isFormFieldsLoading && !this.showSlaPaused && this.firstResponseDue.show;
	}

	@action
	changeDuebyTime(_model, _propertyName, dueByValue) {
		if (dueByValue === undefined || dueByValue === '') return;
		// Call property API to update dueBy.
		this.updateDueBy.perform({ dueByValue });
		return true;
	}

	@task(function* (options) {
		let updatedDate = this.moment.moment(options.dueByValue);
		let newDueBy = updatedDate.locale('en').utc().format();
		yield this.model.changeDueBy({ due_by: newDueBy }).then((resp) => {
			const response = resp?.[this.moduleSingularized];
			if (response) {
				this.store.pushPayload({ [this.modelType]: [response] });

				// modelType - would be modules such as tickets/problems/...
				this.flashMessages.success(this.intl.t(`fs.${this.modelType}.details.due_by_success`));
			} else {
				this.flashErrorMessage();
			}
		}).catch((errorResponse) => {
			if (errorResponse.errors[0].status === HTTP_STATUS_CODES.Forbidden.toString()) {
				this.flashErrorMessage(this.intl.t('fs.tickets.errors.invalid_privilege'));
			} else {
				this.flashErrorMessage(this.intl.t('fs.errors.something_went_wrong'));
			}
		});
	}).drop() updateDueBy;

	flashErrorMessage(errorMsg) {
		this.flashMessages.danger(errorMsg);
	}

	timeFormat(value) {
		let format = this.dateTimeFormats.getFormat['dateTimeWithoutSecsAt'];
		return TimeUtil.formatDate(value, format, this.moment);
	}

	dueByStatus(dueTime, disabledDueBy=false) {
		let now = this.moment.moment();
		let dueTimeDate = this.moment.moment(dueTime);

		if (now > dueTimeDate) {
			let dueDiff = `- ${TimeUtil.getShorthandTimeDiff(dueTimeDate, now)}`;
			if(disabledDueBy) {
				return { state: 'stale', dueValue: dueDiff };
			} else {
				return { state: 'overdue', dueValue: dueDiff };
			}
		} else {
			let dueDiff = TimeUtil.getShorthandTimeDiff(now, dueTimeDate);
			return { state: 'safe', dueValue: dueDiff };
		}
	}
}
