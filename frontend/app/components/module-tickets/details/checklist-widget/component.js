import Component from '@glimmer/component';
import { action } from '@ember/object';
import { run } from '@ember/runloop';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { REACT_COMPONENTS_MAP, LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';
import { CHECKLIST_STATUS, TASK_MANAGEMENT_CHECKLIST_URL } from 'freshservice/constants/service-requests/common';
import { handleException } from 'freshservice/utils/roles-utils';

export default class ModuleTicketsDetailsChecklistWidgetComponent extends Component {
	@service store;
	@service fetch;
	@service intl;
	@service checklistView;
	@service currentUser;
	@service flashMessages;
	@service requestedItems;

	@tracked isLoading = true;
	@tracked checklists = [];
	@tracked hasFetchError = false;
	/** MessageChannel port from MFE host (set when React checklist mounts) — used to push props/expand to React */
	@tracked messagePort;

	@reads('args.model.id') ticketId;

	get reactWidgetComponentMap() {
		return REACT_COMPONENTS_MAP.checklist_widget;
	}

	get expandedIndices() {
		const expandId = this.checklistView.expandReqItemId;
		if (expandId == null || this.checklists.length === 0) return [];
		const idx = this.checklists.findIndex(
			(c) => c.srId === expandId
		);
		return idx >= 0 ? [idx] : [];
	}

	get validationErrorSrId() {
		return this.checklistView.validationErrorSrId;
	}

	get expandSrId() {
		return this.checklistView.expandReqItemId;
	}

	get expandTrigger() {
		return this.checklistView.expandTrigger;
	}

	get hasManageChecklistPrivilege() {
		return this.currentUser.hasScopedAbilities(['manage_checklist'], this.args.model);
	}

	get isChecklistDisabled() {
		return !this.hasManageChecklistPrivilege;
	}

	get accordionTitle() {
		return this.intl.t('fs.tickets.checklist.label');
	}

	/**
	 * View checklist, validation redirect, and similar flows bump `expandTrigger`.
	 * If the sidebar accordion was manually collapsed, open it so scroll targets the visible checklist.
	 */
	@action
	expandAccordionIfClosed() {
		run.schedule('afterRender', () => {
			const root = document.getElementById('ticket-checklist-widget');
			if (!root || root.querySelector('.ui-accordion-item-expanded')) return;
			root.querySelector('.ui-accordion-header-trigger')?.click();
		});
	}

	constructor() {
		super(...arguments);
		if (this.args.model) {
			this.loadChecklists.perform();
		} else {
			this.isLoading = false;
		}
	}

	@action
	reloadChecklists() {
		this.loadChecklists.perform();
	}

	/**
	 * Sidebar widget: loads checklist GET data only when no requested item is still
	 * checklist PENDING for this ticket (aggregate gate). Per-item cards fetch earlier via checklistView.
	 * Always resolves the RI list via requestedItems (store peek/query) so new/deleted items stay in sync.
	 */
	@(task(function* () {
		this.isLoading = true;
		this.checklists = [];
		this.hasFetchError = false;

		const ticketId = this.ticketId;
		if (!ticketId) {
			this.isLoading = false;
			return;
		}

		let itemsArray;
		try {
			const { records } = yield this.requestedItems.loadRequestedItems(ticketId, true);
			itemsArray = records;
		} catch (_error) {
			this.checklists = [];
			this.isLoading = false;
			this.hasFetchError = true;
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			return;
		}

		const pendingItems = itemsArray.filter(
			(ri) => ri.checklist_status === CHECKLIST_STATUS.PENDING
		);
		if (pendingItems.length > 0) {
			this.checklistView.setPendingCount(pendingItems.length);
			this.isLoading = true;
			return;
		}

		const withChecklist = itemsArray
			.filter((ri) => ri.checklist_status === CHECKLIST_STATUS.CHECKLIST_MATCHED && ri.checklist_id)
			.map((ri) => ({ ri, checklistId: ri.checklist_id }));

		if (withChecklist.length === 0) {
			this.checklists = [];
			this.isLoading = false;
			return;
		}

		try {
			const results = yield Promise.all(
				withChecklist.map(({ ri, checklistId }) => this.fetchChecklist.perform(checklistId, ri))
			);
			this.checklists = results.filter(Boolean);
			this.isLoading = false;

		} catch (error) {
			this.checklists = [];
			this.hasFetchError = true;
			this.isLoading = false;
			handleException({
				errors: error?.errors || [],
				fallbackLocaleKey: 'fs.errors.something_went_wrong',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
		}
	}).restartable()) loadChecklists;

	@(task(function* (checklistId, requestedItem) {
		const data = yield this.checklistView.fetchChecklist(checklistId);
		if (!data) return null;
		const srId = requestedItem.id;
		return {
			...data,
			id: data.id,
			srId,
			srTitle: requestedItem.item?.name ?? '',
			srIconUrl: requestedItem.item?.icon_detail?.url,
			disabled: Boolean(data.frozen) || this.checklistView.getSrDisabled(srId) === true,
		};
	})) fetchChecklist;

	/**
	 * Captures the MessageChannel port when the MFE React bundle mounts, then syncs checklist state.
	 */
	@action
	eventLifecycleCallback(message, messagePort) {
		if (message?.action === LIFECYCLE_EVENTS.componentMounted) {
			this.messagePort = messagePort;
			this.notifyReactPropsUpdate();
			this.notifyReactExpandChange();
		}
	}

	/**
	 * Pushes isLoading, checklists, and hasFetchError to React when they change.
	 * React only receives props once at bootstrap; Ember pushes updates via the MFE message channel.
	 */
	@action
	notifyReactPropsUpdate() {
		if (!this.messagePort) return;
		const detail = {
			isLoading: this.isLoading,
			checklists: this.checklists ?? [],
			hasFetchError: this.hasFetchError,
		};
		this.messagePort.postMessage({
			action: 'checklistPropsUpdate',
			payload: detail,
		});
	}

	/**
	 * Pushes expand / validation SR ids to React when checklistView state changes after initial render.
	 */
	@action
	notifyReactExpandChange() {
		if (!this.messagePort) return;
		const detail = {
			expandSrId: this.expandSrId ?? null,
			validationErrorSrId: this.validationErrorSrId ?? null,
		};
		this.messagePort.postMessage({
			action: 'checklistExpandRequest',
			payload: detail,
		});
	}

	_clearValidationErrorIfComplete(checklistId, srId) {
		if (this.checklistView.validationErrorSrId != srId) return;
		const checklist = this.checklists.find((c) => c.id === checklistId);
		if (checklist && !this.checklistView.hasMandatoryUnchecked(checklist)) {
			this.checklistView.clearValidationError();
		}
	}

	@action
	async handleChecklistItemToggle(srId, checklistId, itemId, checked) {
		const url = this.intl.formatMessage(TASK_MANAGEMENT_CHECKLIST_URL, {
			checklistId,
		});
		const body = {
			checklist: {
				items: [{ id: itemId, checked }],
			},
		};
		try {
			const response = await this.fetch.request(url, {
				method: 'PATCH',
				body,
			});
			const checklistItems = response?.checklist?.items;
			if (checklistItems) {
				const checklist = this.checklists.find((c) => c.id === checklistId);
				if (checklist) {
					checklist.items = checklistItems;
					this.checklistView.updateChecklistItems(checklistId, checklistItems);
					this._clearValidationErrorIfComplete(checklistId, srId);
					this.checklists = [...this.checklists];
				}
			}
		} catch (error) {
			handleException({
				errors: error?.errors || [],
				fallbackLocaleKey: 'fs.errors.something_went_wrong',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
		}
	}

	willDestroy() {
		super.willDestroy?.();
		this.checklistView.resetPendingState();
		this.checklistView.clearChecklistCache();
	}
}
