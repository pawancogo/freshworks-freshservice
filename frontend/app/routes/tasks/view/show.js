import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { isEmpty, isPresent } from '@ember/utils';

import { FIELD_NAME_ALIAS, CONDITION_HASH_FOR_DEFAULT_FIELDS } from 'freshservice/constants/module-view';
import MODULE_CONFIG from 'freshservice/constants/tasks/module-config';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { jsonStringify } from 'freshservice/utils/common';
import { getQueryParams } from 'freshservice/utils/module-view';

export default class TasksViewShowRoute extends Route {
	@service store;
	@service router;
	@service('tasks') tasksService;
	@service tasksMigrate;

	queryParams = {
		page: { refreshModel: true },
		per_page: { refreshModel: true },
		order_by: { refreshModel: true },
		order_type: { refreshModel: true },
		query_hash: { refreshModel: true },
		default_query: { refreshModel: true }
	};

	beforeModel(transition) {
		return new Promise((resolve) => {
			const isMigrated = this.tasksMigrate.migrateUrlQueryParams(transition);
			if(isMigrated !== true) {
				resolve();
			}
		});
	}

	get queryParamsFromSession() {
		return getQueryParams(this.tasksService, 'viewQueryHash', 'pageParamsPref');
	}

	get queryParamsFromStorage() {
		return getQueryParams(this.tasksService, 'viewQueryHashFromStorage', 'pageParamsPrefFromStorage');
	}

	updateDefaultQueryHash(params, view) {
		// if default_query -> 1, combine view and default query hash for dashboard redirection
		if (!isEmpty(params.query_hash) && +params.default_query === 1) {

			// this is added in case if already view queryHash is dirty we have to
			// revert previous queryHash and apply new queryHash from dashboard
			if (view.hasDirtyAttributes) {
				view.rollbackAttributes();
			}

			let taskFieldNameKeys = Object.keys(FIELD_NAME_ALIAS);
			let queryHash = JSON.parse(params.query_hash);
			let defaultQueryHash = view.queryHash.filter(query => query.condition !== 'created_at') || []; //created at should not present in query hash in case of ember redirection

			queryHash.forEach((queryElement) => {
				let condition, index, defaultFieldMap;
				if (taskFieldNameKeys.includes(queryElement.condition)) {
					condition = FIELD_NAME_ALIAS[queryElement.condition];
				} else {
					condition = queryElement.condition;
				}

				// Handle operator assignment for default and custom fields
				defaultFieldMap = CONDITION_HASH_FOR_DEFAULT_FIELDS['task'][condition];
				if (defaultFieldMap) {
					queryElement.operator = defaultFieldMap.operator;
					if (defaultFieldMap.operator === "is_in" || (defaultFieldMap.operator === "is" && ["workspace_id", "parent_workspace_id"].includes(condition))) {
						queryElement.value = [queryElement.value];
					}
				}
				queryElement.condition = condition;

				//If index matches, update default queryhash with incoming queryhash
				index = view.queryHash?.findIndex(query => query.condition === condition);
				if (index !== -1 && index !== undefined) {
					defaultQueryHash[index] = queryElement;
				} else {
					defaultQueryHash.push(queryElement);
				}
			});

			this.tasksService.viewQueryHash = jsonStringify(defaultQueryHash);
		}
	}

	shouldReloadForm(viewId, reload) {
		if (this.tasksService.selectedView?.view !== viewId) {
			this.tasksService.isViewLoading = reload;
		}
	}

	async getView(viewId) {
		// temp hack
		this.shouldReloadForm(viewId, true);
		let view = await this.store.findRecord(MODULE_CONFIG.moduleViewModel, viewId, { reload: true }).catch((e) => {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			// clear queryparams, pageparams and set default view in localstorage
			this.tasksService.clearViewQueryHash();
			this.tasksService.clearPageParams();
			this.tasksService.selectedView = MODULE_CONFIG.defaultView;

			if (+e?.errors[0]?.status === HTTP_STATUS_CODES.NotFound || +e?.errors[0]?.status === HTTP_STATUS_CODES.Forbidden) {
				this.transitionTo(MODULE_CONFIG.viewRoute, MODULE_CONFIG.defaultView);
				const unKnownRecord = this.store.peekRecord(MODULE_CONFIG.moduleViewModel, viewId);
				if (unKnownRecord) this.store.unloadRecord(unKnownRecord);
			}
		});
		this.shouldReloadForm(view?.id, false);

		// update view in localstorage when view is changed or loaded initially
		if (view) {
			this.tasksService.selectedView = view.id;
		}
		return view;
	}

	/**
	 * Returning params along with view
	 *
	 * @param {Object} params
	 * @returns {Object} Returns the same params & selected view
	 */
	async model(params) {
		let view = await this.getView(params.view);
		this.updateDefaultQueryHash(params, view);
		return { params, view };
	}

	afterModel({ params, view }) {
		if (isPresent(params.query_hash)) {
			view.queryHash = this.tasksService.viewQueryHash;
		}
	}

}
