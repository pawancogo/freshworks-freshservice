import Service from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import {
	CHECKLIST_STATUS,
	TASK_MANAGEMENT_CHECKLIST_URL,
} from 'freshservice/constants/service-requests/common';

/**
 * Coordinates checklist state and data between requested-item-card and ChecklistWidget.
 *
 * UI state: expandReqItemId, validationErrorSrId, refreshTrigger, pending count
 * Data: caches fetched checklists by checklistId (single source, no duplicate API calls)
 */
export default class ChecklistViewService extends Service {
	@service fetch;
	@service intl;

	@tracked expandReqItemId = null;
	@tracked refreshTrigger = 0;
	@tracked validationErrorSrId = null;
	@tracked expandTrigger = 0;
	@tracked checklistCacheVersion = 0;

	_pendingCount = 0;
	_checklistCache = new Map();
	_fetchPromises = new Map();
	/** Per-srId: card syncs disableFulFillBtn — bumps refreshTrigger so widget reloads and checklist GET returns updated `frozen` */
	_srDisabledMap = new Map();

	requestViewChecklist(reqItemId) {
		this.expandReqItemId = reqItemId;
		if (this.expandReqItemId !== this.validationErrorSrId) {
			this.clearValidationError();
		}
		this.expandTrigger++;
	}

	clearExpandReqItemId() {
		this.expandReqItemId = null;
	}

	/**
	 * @param {number} count - number of PENDING checklist items for this ticket (aggregate gate for sidebar widget)
	 */
	setPendingCount(count) {
		this._pendingCount = count;
	}

	/**
	 * Called by checklistRtsHandler after reqItem.reload() completes.
	 * Store records are already updated; triggers widget reload once all pending items resolve.
	 */
	itemResolved() {
		this._pendingCount = Math.max(0, this._pendingCount - 1);
		if (this._pendingCount === 0) {
			this.refreshTrigger += 1;
		}
	}

	/**
	 * After a requested item is successfully destroyed: drop its checklist cache row, reconcile pending
	 * aggregate count if RTS will never arrive, and bump refresh so the sidebar re-renders.
	 *
	 * @param {object} opts
	 * @param {string|number|null} [opts.checklistId]
	 * @param {string|null} [opts.checklistStatus]
	 * @param {string|number|null} [opts.srId] — requested-item id
	 */
	requestedItemDeleted(reqItem) {
		const { checklistId, checklistStatus, srId } = reqItem;
		if (checklistId != null) {
			this.invalidateChecklistCache(checklistId);
		}
		if (checklistStatus === CHECKLIST_STATUS.PENDING && this._pendingCount > 0) {
			this._pendingCount = Math.max(0, this._pendingCount - 1);
		}
		if (srId != null) {
			this._srDisabledMap.delete(srId);
			if (this.validationErrorSrId === srId) {
				this.clearValidationError();
			}
			if (this.expandReqItemId === srId) {
				this.clearExpandReqItemId();
			}
		}
		this.refreshTrigger += 1;
	}

	hasMandatoryUnchecked(checklistData) {
		if (!checklistData?.items) return false;
		return checklistData.items.some((item) => item.mandatory && !item.checked);
	}

	setValidationError(reqItemId) {
		this.validationErrorSrId = reqItemId ?? null;
		this.expandTrigger++;
	}

	clearValidationError() {
		this.validationErrorSrId = null;
	}

	resetPendingState() {
		this._pendingCount = 0;
		this.validationErrorSrId = null;
		this.expandTrigger = 0;
		this._srDisabledMap.clear();
	}

	/**
	 * Called when requested-item-card syncs fulfillment-style disabled state (fulfill button,
	 * loaner Delivered, etc.). Optionally pass `checklistId` so only that checklist cache entry
	 * is dropped before refresh (other cached checklists stay intact).
	 */
	setSrDisabled(reqItemId, disabled, checklistId) {
		const prev = this._srDisabledMap.get(reqItemId);
		if (prev !== disabled) {
			this._srDisabledMap.set(reqItemId, disabled);
			if (checklistId != null) {
				this.invalidateChecklistCache(checklistId);
			}
			this.refreshTrigger += 1;
		}
	}

	getSrDisabled(reqItemId) {
		return this._srDisabledMap.has(reqItemId) ? this._srDisabledMap.get(reqItemId) : null;
	}

	// --- Checklist data (shared cache) ---

	getChecklist(checklistId) {
		return this._checklistCache.get(checklistId) ?? null;
	}

	async fetchChecklist(checklistId) {
		if (!checklistId) return null;
		const cached = this._checklistCache.get(checklistId);
		if (cached) return cached;

		let promise = this._fetchPromises.get(checklistId);
		if (!promise) {
			promise = this._doFetchChecklist(checklistId);
			this._fetchPromises.set(checklistId, promise);
		}
		const data = await promise;
		this._fetchPromises.delete(checklistId);
		return data;
	}

	async _doFetchChecklist(checklistId) {
		const url = this.intl.formatMessage(TASK_MANAGEMENT_CHECKLIST_URL, { checklistId });
		try {
			const response = await this.fetch.request(url, { method: 'GET' });
			const data = response.checklist;

			this._checklistCache.set(checklistId, data);
			this.checklistCacheVersion = this.checklistCacheVersion + 1;
			return data;
		} catch (error) {
			console.error('Error fetching checklist', checklistId, error);
			throw error;
		}
	}

	updateChecklistItems(checklistId, items) {
		const cached = this._checklistCache.get(checklistId);
		if (cached && items) {
			cached.items = items;
			this.checklistCacheVersion = this.checklistCacheVersion + 1;
		}
	}

	/** Drop one checklist from cache so the next fetchChecklist GETs fresh data (e.g. updated `frozen`). */
	invalidateChecklistCache(checklistId) {
		if (checklistId == null) return;
		this._checklistCache.delete(checklistId);
		this._fetchPromises.delete(checklistId);
		this.checklistCacheVersion = this.checklistCacheVersion + 1;
	}

	clearChecklistCache() {
		this._checklistCache.clear();
		this._fetchPromises.clear();
		this.checklistCacheVersion = this.checklistCacheVersion + 1;
	}
}
