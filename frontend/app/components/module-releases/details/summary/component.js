import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

import { RESOLVED_STATUSES } from 'freshservice/constants/releases/summary-constants';
import { SUMMARY, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/releases/details';
import { next } from '@ember/runloop';
import { handleScrollEvent, toggleStatusInHeaderCb } from 'freshservice/utils/tcpr/common';

export default class ModuleReleasesDetailsSummaryComponent extends Component {
	@service intl;
	@service currentUser;
	@service moduleFields;
	@service currentAccount;

	sidebarSelector = '#widgets-sidebar';
	visibleIdentifierSelector = '.release-summary';
	scrollElemTarget = '.tcpr-summary-and-actions';

	get summaryWidgetId() {
		return WIDGET_ID_BY_NAME[SUMMARY];
	}

	get model() {
		return this.args.model;
	}

	get isCompletedItem() {
		return RESOLVED_STATUSES.includes(this.model.currentStatus);
	}

	get releaseType() {
		let releaseTypeField = this.moduleFields.getFormField('release_type', this.args.moduleConfig.module);
		return releaseTypeField.choices.find(x => x.id === +this.args.model.releaseType);
	}

	get canShowWorkDates() {
		return this.args.model.workStartDate;
	}

	get workDates() {
		return [
			{
				label: this.intl.t('fs.common.start_date'),
				value: this.args.model.workStartDate,
				id: 'start-date',
				canRender: this.args.model.workStartDate
			},
			{
				label: this.intl.t('fs.common.end_date'),
				value: this.args.model.workEndDate,
				id: 'end-date',
				canRender: (this.args.model.workStartDate && this.args.model.workEndDate)
			}
		];
	}

	constructor() {
		super(...arguments);

		this.toggleStatusInHeaderListener = this.toggleStatusInHeader.bind(this);
		next(() => this.attachScrollEvent());
	}

	attachScrollEvent() {
		handleScrollEvent(this.sidebarSelector, this.toggleStatusInHeaderListener, true);
	}

	toggleStatusInHeader() {
		toggleStatusInHeaderCb(this.sidebarSelector, this.visibleIdentifierSelector, this.scrollElemTarget);
	}

	willDestroy() {
		super.willDestroy(...arguments);

		handleScrollEvent(this.sidebarSelector, this.toggleStatusInHeaderListener, false);
	}
}
