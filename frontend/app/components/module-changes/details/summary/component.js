import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

import { RESOLVED_STATUSES } from 'freshservice/constants/changes/summary-constants';
import { SUMMARY, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/changes/details';
import { next } from '@ember/runloop';
import { handleScrollEvent, toggleStatusInHeaderCb } from 'freshservice/utils/tcpr/common';

export default class ModuleChangesDetailsSummaryComponent extends Component {
	@service intl;
	@service currentUser;
	@service moduleFields;
	@service currentAccount;

	sidebarSelector = '#widgets-sidebar';
	visibleIdentifierSelector = '.approval-info';
	scrollElemTarget = '.tcpr-summary-and-actions';

	get summaryWidgetId() {
		return WIDGET_ID_BY_NAME[SUMMARY];
	}

	get model() {
		return this.args.model;
	}

	get showResolutionHours() {
		return !this.hideDueBy && this.isCompletedItem;
	}

	get isCompletedItem() {
		return RESOLVED_STATUSES.includes(this.model.currentStatus);
	}

	get summaryFieldLabels() {
		return this.args.summaryFieldLabels;
	}

	get hideDueBy() {
		return !(this.currentAccount.isChangeSlaPolicyEnabled && this.model.dueBy);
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
