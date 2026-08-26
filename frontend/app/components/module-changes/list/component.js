import { action, set } from '@ember/object';
import window from 'ember-window-mock';
import { inject as service } from '@ember/service';

import TCPRListComponent from 'freshservice/Class/components/tcpr/list';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';
import { TABLE_CONFIG } from 'freshservice/constants/changes/table-config';
import { jsonStringify } from 'freshservice/utils/common';
import { isEmpty } from '@ember/utils';
import { modifyChangePayloadOnRedirection } from 'freshservice/utils/module-view';

export default class ModuleChangesListComponent extends TCPRListComponent {
	topicComplete = window.localStorage.getItem('topic_complete') ? JSON.parse(window.localStorage.getItem('topic_complete')) : {};
	property = 'mitigate_risks';
	@service('empty-state') emptyStateService;

	constructor() {
		const opts = {
			moduleConfig: MODULE_CONFIG,
			tableConfig: TABLE_CONFIG,
			abilities: {
				canView: ['view_changes'],
				canPerformBulkAction: ['edit_changes', 'delete_changes', 'move_changes'],
				canEdit: ['edit_changes'],
				canDelete: ['delete_changes'],
				canCreateAndUpdateView: ['view_changes'],
			},
			scopedAbilities: {},
			options: {
				showRtsAutoRefreshNotifications: true,
				exportUnsupportedViews: ['deleted'],
				bannerSupportedViews: ['deleted'],
				tablePaddingRequiredViews: ['deleted'],
			}
		};

		super(opts, ...arguments);

		// fetching all the maintenance windows
		if (this.moduleService) {
			this.moduleService.fetchAllMaintenanceWindows.perform();
		}
	}

	get showFeatureNudge() {
		return (
			!(this.currentAccount.id % 2 == 0)
			&& this.currentUser.isPlayGod
			&& this.currentAccount.hasTempFeature('onboarding_v3')
			&& this.currentUser.hasAbility('admin_tasks')
			&& (this.currentAccount.showRecommendedFeatures && this.currentAccount.subscription.account_in_trail)
			&& !(this.topicComplete[`discover_${this.property}`] || Object.prototype.hasOwnProperty.call(this.topicComplete, this.property))
			&& !this.emptyStateService.shouldShowEmptyState
		);
	}

	get changeCalendarUrl() {
		let url = `/a/calendar/work?entity_type=${this.module}&cache=true&fromEmber=true&`;
		if(this.queryHashObj.advancedQueryHash) {
			return `${url}emberAdvQueryHash=${this.queryHashObj.advancedQueryHash}`;
		} else if(this.queryHashObj.basicQueryHash) {
			return `${url}emberQueryHash=${this.queryHashObj.basicQueryHash}`;
		}
		return url;
	}

	get queryHashObj() {
		let advancedQueryHash, basicQueryHash;
		if(!isEmpty(this.moduleService.viewAdvancedQueryHash)) {
			advancedQueryHash = jsonStringify(this.moduleService.viewAdvancedQueryHash);
		} else if ((isEmpty(this.moduleService.viewQueryHash) && !isEmpty(this.args.modelView?.advancedQueryHash))) {
			advancedQueryHash = modifyChangePayloadOnRedirection(this.args.modelView?.advancedQueryHash, true, this.module);
			advancedQueryHash = jsonStringify(advancedQueryHash);
		} else if (!isEmpty(this.moduleService.viewQueryHash)) {
			basicQueryHash = jsonStringify(this.moduleService.viewQueryHash);
		} else {
			if(!isEmpty(this.args.modelView?.queryHash)) {
				basicQueryHash = modifyChangePayloadOnRedirection(this.args.modelView?.queryHash, false, this.module);
			}
			basicQueryHash = jsonStringify(basicQueryHash);
		}

		return {
			basicQueryHash: basicQueryHash,
			advancedQueryHash: advancedQueryHash
		}
	}

	/**
	 *  This is used to open work calender for `change` module with `data-ember-transition`
	 */
	get changeCalendarTransition() {
		const transitionTo = {
			name: 'calendar.work',
			options: {
				queryParams: { 
					'entity_type': this.module,
					'cache': true,
					'fromEmber': true,
					'emberQueryHash': this.queryHashObj.basicQueryHash,
					'emberAdvQueryHash': this.queryHashObj.advancedQueryHash,
				}
			}
		}
		return jsonStringify(transitionTo);
	}

	@action
	openBulkActionsFailedEntityModal(){
		this.updateModal("bulkActionsFailedEntityModal", true);
	}

	@action
	updateModal(...params) { // [attr, value]
		set(this, params[0], params[1]);
	}

	@action
	openExploreChangeManagement() {
		this.topicComplete[`discover_${this.property}`] = false;
		window.localStorage.setItem('topic_complete', JSON.stringify(this.topicComplete));
		this.navigateToDetails({
			queryParamName: ['topic', 'source_page'], urlHashParam: [this.property, 'list']
		}, { displayId: '1' }); // will open change id `1` for explore change management in any case
	}
}
