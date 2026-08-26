import Component from '@glimmer/component';
import { action } from '@ember/object';
import { guidFor } from '@ember/object/internals';
import { inject as service } from '@ember/service';
import { SUMMARY, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/problems/details';
import { handleFormSubmitFailure } from 'freshservice/utils/form-field-utils/common';
import { next } from '@ember/runloop';
import { handleScrollEvent, toggleStatusInHeaderCb } from 'freshservice/utils/tcpr/common';
import { PROBLEM_STATUS_ID_BY_VALUE } from "freshservice/constants/problems/common";

export default class ModuleProblemsDetailsSummaryComponent extends Component {
	@service intl;
	@service store;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;

	elementId = guidFor({});

	sidebarSelector = '#widgets-sidebar';
	visibleIdentifierSelector = '.toggle-mark-as-known-error';
	scrollElemTarget = '.tcpr-summary-and-actions';

	get summaryWidgetId() {
		return WIDGET_ID_BY_NAME[SUMMARY];
	}

	get model() {
		return this.args.model;
	}

	get showResolutionHours() {
		return this.currentAccount.isProblemSlaPolicyEnabled && this.isCompletedItem;
	}

	get isCompletedItem() {
		return PROBLEM_STATUS_ID_BY_VALUE['CLOSED'] === this.model.currentStatus;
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

	@action
	async onKnownErrorToggle(val) {
		const oldToggleValue = this.model.knownError
		this.model.knownError = val;
		const data = await this.model.updateKnownError({ 'known_error': val })
			.catch((errorResponse) => {
				handleFormSubmitFailure(this.flashMessages, this.intl, errorResponse, {});
				this.model.knownError = oldToggleValue;
			});
		data && this.store.pushPayload(data);
	}

	willDestroy() {
		super.willDestroy(...arguments);

		handleScrollEvent(this.sidebarSelector, this.toggleStatusInHeaderListener, false);
	}
}
