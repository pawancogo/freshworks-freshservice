import Component from '@glimmer/component';
import InfinityModel from 'ember-infinity/lib/infinity-model';

import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

import { jsonStringify } from 'freshservice/utils/common';
import dragDropLib from 'freshservice/utils/drag-sort-lib';
import { TRIGGERS_PAGE_LIMIT, ACTIVE_TRIGGER_TYPE_CONDITION } from 'freshservice/constants/triggers/form';

const extendedInfinityModel = InfinityModel.extend({
	canLoadMore: true,
	afterInfinityModel(data) {
		this.canLoadMore = data?.meta?.has_next;
	}
});

export default class ModuleTriggersReorderComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service moment;
	@service infinity;
	@service flashMessages;
	@service currentAccount;
	@service dateTimeFormats;

	perPage = TRIGGERS_PAGE_LIMIT;
	workspaceId = this.currentAccount.currentWorkspaceId;

	@tracked searchText = '';
	@tracked wsTriggers = [];
	@tracked reorderPosition = {};
	@tracked initPosition = {};

	constructor() {
		super(...arguments);

		this.fetchWsSurveyTriggersTask.perform();
	}

	get queryParams() {
		let queryParams = { per_page: this.perPage, adapterOptions: { workspaceId: this.workspaceId } };
		queryParams['query_hash'] = jsonStringify(ACTIVE_TRIGGER_TYPE_CONDITION);

		return queryParams;
	}

	get reorderIndexDDChoices() {
		const indexChoices = this.wsTriggers.map((_, index) => index + 1);
		return this.searchText ? indexChoices.filter(choice => choice.toString().includes(this.searchText)) : indexChoices;
	}

	get disableReorderBtn() {
		return Object.keys(this.reorderPosition).length === 0;
	}

	get surveyTriggersInitHash() {
		return this.store.peekAll('survey-trigger').toArray();
	}

	@(task(function* () {
		try {
			this.wsTriggers = yield this.infinity.model('survey-trigger', this.queryParams, extendedInfinityModel);
		} catch {
			this.flashMessages.clearMessages();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchWsSurveyTriggersTask;

	@action
	async reorderSave() {
		await this.fetch.request(`ws/${this.workspaceId}/survey-triggers/reorder`, {
			method: 'PATCH',
			body: {
				reorderlist: this.reorderPosition,
				initial_items_position: this.initPosition
			}
		}).then(() => {
			this.flashMessages.success(this.intl.t('fs.surveys.reorder_success'));
			this.hideReorderSection();
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}

	@action
	loadMoreTriggers(config) {
		config.canLoadMore && this.infinity.infinityLoad(config);
	}

	@action
	triggerCreatedAtDate(triggerCreatedAt) {
		const dateFormat = this.dateTimeFormats.getFormat["dateWithoutDayFormatted"];
		return this.moment.moment(triggerCreatedAt).format(dateFormat);
	}

	@action
	incrementIndexBy1(pos) {
		// Increases the given position by 1, used for adjusting 0-based index to 1-based display
		return pos + 1; 
	}

	@action
	updateTriggerReorderList(targetList) {
		this.wsTriggers = targetList;
	}

	@action
	updateElementPosition({ event, element }) {
		if (event && element) {
			dragDropLib.updateElementPosition(event, element, '.trigger-item-card');
		}
	}


	/**
	 * Reorders items in a trigger list and updates their positions.
	 * 
	 * This method handles the reordering of items when they are dragged and dropped
	 * within the same list or between different lists. It performs the following steps:
	 * 
	 * 1. Checks if the source and target positions are different to avoid unnecessary operations.
	 * 2. Moves the item from the source position to the target position.
	 * 3. Determines the range of positions affected by the move.
	 * 4. Updates the trigger reorder list.
	 * 5. Recalculates and updates the positions of all affected items.
		**/
	@action
	reorderTriggerList({ sourceList, sourceIndex, targetList, targetIndex }) {
		if (sourceList === targetList && sourceIndex === targetIndex) {
			return;
		}

		let item = sourceList.objectAt(sourceIndex);

		targetList.removeAt(sourceIndex);
		targetList.insertAt(targetIndex, item);

		let startPos = sourceIndex;
		let endPos = targetIndex;

		if (sourceIndex > targetIndex) {
			startPos = targetIndex;
			endPos = sourceIndex;
		}

		this.updateTriggerReorderList(targetList);

		for (let pos = startPos; pos <= endPos; pos++) {
			item = targetList.objectAt(pos);
			this.reorderPosition = {
				...this.reorderPosition,
				[item.id]: pos + 1
			};

			const orginalPos = this.surveyTriggersInitHash?.findIndex((trigger) => trigger.id === item.id) || 0;
			this.initPosition = {
				...this.initPosition,
				[item.id]: orginalPos + 1
			};
			
		}
	}

	@action
	updateOrderByInput(index, target, dropdown) {
		const sourceIndex = index;
		const targetIndex = target - 1;

		this.reorderTriggerList({
			sourceList: this.wsTriggers,
			sourceIndex,
			targetList: this.wsTriggers,
			targetIndex
		});

		dropdown?.actions?.close();
	}

	@action
	hideReorderSection() {
		this.args.toggleReorderSection?.(false);
	}

	@action
	onCloseDropdown() {
		this.searchText = '';
	}
}
