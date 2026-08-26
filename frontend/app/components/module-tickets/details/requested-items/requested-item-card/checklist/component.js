import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { CHECKLIST_STATUS } from 'freshservice/constants/service-requests/common';
import { CHECKLIST, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/tickets/details';

export default class ChecklistComponent extends Component {
	@service store;
	@service checklistView;
	@service widgetsSidebar;
	@service('sockets.requested-item-rts') _requestedItemRts;

	@tracked _checklistInsertAnimating = false;

	get checklistItems() {
		return this.args.checklistData?.items ?? [];
	}

	get completedCount() {
		const items = this.checklistItems;
		return items.filter((i) => i.checked).length;
	}

	get totalCount() {
		return this.checklistItems.length;
	}

	get progressPercentage() {
		const total = this.totalCount;
		if (total === 0) return 0;
		return Math.round((this.completedCount / total) * 100);
	}

	/** Card UI: only after fetch success or failure — not while waiting on checklist API. */
	get shouldRenderChecklistBody() {
		return this.args.checklistFetchFailed || this.args.checklistData != null;
	}

	constructor() {
		super(...arguments);
		this.syncChecklistReactiveSideEffects();
	}

	willDestroy() {
		super.willDestroy?.();
		this._requestedItemRts.unsubscribeChecklist(this.args.reqItem?.id);
	}

	@action
	setupChecklistRts() {
		const checklistStatus = this.args.checklistStatus;
		const reqItemId = this.args.reqItem.id;
		if (checklistStatus === CHECKLIST_STATUS.PENDING && reqItemId) {
			this._requestedItemRts.subscribeChecklist(reqItemId, this.checklistRtsHandler.bind(this));
		}
	}

	@action
	onChecklistDisabledChange() {
		this.checklistView.setSrDisabled(
			this.args.reqItem.id,
			this.args.checklistWidgetSyncDisabled,
			this.args.checklistId
		);
	}

	/** Re-runs RTS subscription + SR disabled sync when tracked deps change (did-update does not run on first render). */
	@action
	syncChecklistReactiveSideEffects() {
		this.setupChecklistRts();
		this.onChecklistDisabledChange();
	}

	checklistRtsHandler(payload) {
		const { NO_CHECKLIST, NO_CHECKLIST_MATCHED, CHECKLIST_MATCHED } = CHECKLIST_STATUS;
		if (![NO_CHECKLIST, NO_CHECKLIST_MATCHED, CHECKLIST_MATCHED].includes(payload.checklist_status)) return;

		const reqItem = this.args.reqItem;
		this.store.push({
			data: {
				id: reqItem.id,
				type: 'requested-item',
				attributes: {
					checklist_status: payload.checklist_status,
					checklist_id: payload.checklist_id || null,
				},
			},
		});

		if (payload.checklist_status === CHECKLIST_STATUS.CHECKLIST_MATCHED) {
			this.args.setChecklistFetchFailed?.(false);
			this.fetchChecklistIfReady();
		}

		this._requestedItemRts.unsubscribeChecklist(reqItem.id);
		this.checklistView.itemResolved();
	}

	@action
	onChecklistSectionInserted() {
		if (!this.args.isCardExpanded) return;
		this._checklistInsertAnimating = true;
		requestAnimationFrame(() => {
			this._checklistInsertAnimating = false;
		});
	}

	@action
	async fetchChecklistIfReady() {
		if (!this.args.shouldShowChecklist || this.args.checklistData || this.args.checklistFetchFailed) return;
		const checklistId = this.args.checklistId;
		if (!checklistId) return;
		try {
			await this.checklistView.fetchChecklist(checklistId);
		} catch {
			this.args.setChecklistFetchFailed?.(true);
		}
	}

	@action
	onViewChecklist() {
		this.checklistView.requestViewChecklist(this.args.reqItem.id);
		this.widgetsSidebar.triggerWidgetIcon({
			id: CHECKLIST,
			widgetId: WIDGET_ID_BY_NAME[CHECKLIST],
			isAccordion: true,
		});
	}
}
