import Service, { inject as service } from '@ember/service';
import { jsonStringify } from 'freshservice/utils/common';
import { getUrlParams } from 'freshservice/utils/module-view';

/**
 * Service responsible for migrating task-related data structures
 * Handles migration of workspace query hash formats and URL parameters for tasks
 */
export default class TasksMigrateService extends Service {
	@service('tasks') tasksService;
	@service currentAccount;
	@service currentUser;

	updateUrlQueryParams(updatedQueryParams, key) {
		const url = new URL(window.location.href);
		url.searchParams.set(key, updatedQueryParams);
		window.location.href = url.toString();
	}

	/**
	 * Migrates URL query parameters and redirects using window.location.href if needed for task routes
	 * @param {Object} transition - The current route transition object
	 * @returns {boolean} - True if redirect was performed, false otherwise
	 */
	migrateUrlQueryParams(transition) {
		try {
			// Skip migration for internal transitions - already migrated
			if (transition?.from) {
				return false;
			}

			const urlParams = getUrlParams();
			// Only process task view routes with the feature flag enabled
			if (!this.currentAccount.hasTempFeature('msp_ws_multi_select') ||
				!transition?.targetName?.includes('tasks.view.show') ||
				!urlParams.isPresent) {
				return false;
			}

			const currentQueryParams = urlParams.params;

			if (currentQueryParams.query_hash) {
				const migratedQueryHash = this._migrateQueryHashString(currentQueryParams.query_hash);
				if (migratedQueryHash !== currentQueryParams.query_hash) {
					this.updateUrlQueryParams(migratedQueryHash, 'query_hash');
					return true; // Migration performed
				}
			}
		} catch (error) {
			console.error('Error during task URL query parameter migration:', error);
		}
	}

	/**
	 * Migrates a single query hash string from old format to new format for tasks
	 * Tasks have workspace_id values as arrays of strings/numbers that need to be converted to object arrays
	 * Tasks only have basic filters (no advanced filters)
	 * @param {string} queryHashString - JSON string of query hash (array format)
	 * @returns {string} - Migrated query hash string
	 * @private
	 */
	_migrateQueryHashString(queryHashString) {
		try {
			const queryHash = JSON.parse(queryHashString);

			if (!Array.isArray(queryHash)) {
				return queryHashString;
			}

			let migrated = false;

			// Find and migrate workspace_id conditions for tasks
			const workspaceIdQuery = queryHash.find(hash => hash.condition === 'workspace_id');

			if (workspaceIdQuery && Array.isArray(workspaceIdQuery.value)) {
				// For tasks, workspace_id values are arrays of strings/numbers that need to be converted to object arrays
				const needsMigration = workspaceIdQuery.value.some(val =>
					typeof val === 'string' || typeof val === 'number'
				);

				if (needsMigration) {
					workspaceIdQuery.value = workspaceIdQuery.value.map(val => ({ id: val }));
					workspaceIdQuery.operator = 'is_in';
					migrated = true;
				}
			}
			return migrated ? jsonStringify(queryHash) : queryHashString;
		} catch (error) {
			console.warn('Failed to parse task query hash for migration:', error);
			return queryHashString;
		}
	}
}
