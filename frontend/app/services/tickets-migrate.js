import Service, { inject as service } from '@ember/service';
import { jsonStringify } from 'freshservice/utils/common';
import { getUrlParams } from 'freshservice/utils/module-view';

export default class TicketsMigrateService extends Service {
	@service tickets;
	@service currentAccount;
	@service currentUser;

	updateUrlQueryParams(updatedQueryParams, key) {
		const url = new URL(window.location.href);
		url.searchParams.set(key, updatedQueryParams);
		window.location.href = url.toString();
	}

	/**
	 * Migrates URL query parameters and redirects using window.location.href if needed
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
			// Only process ticket view routes with the feature flag enabled
			if (!this.currentAccount.hasTempFeature('msp_ws_multi_select') ||
				!transition?.targetName?.includes('tickets.view.show') ||
				!urlParams.isPresent) {
				return;
			}

			const currentQueryParams = urlParams.params;

			// Migrate query_hash if present
			if (currentQueryParams.query_hash) {
				const migratedQueryHash = this._migrateQueryHashString(currentQueryParams.query_hash);
				if (migratedQueryHash !== currentQueryParams.query_hash) {
					this.updateUrlQueryParams(migratedQueryHash, 'query_hash');
					return true; // Migration performed
				}
			}

			// Migrate advanced_query_hash if present
			if (currentQueryParams.advanced_query_hash) {
				const migratedAdvancedQueryHash = this._migrateQueryHashString(currentQueryParams.advanced_query_hash, true);
				if (migratedAdvancedQueryHash !== currentQueryParams.advanced_query_hash) {
					this.updateUrlQueryParams(migratedAdvancedQueryHash, 'advanced_query_hash');
					return true; // Migration performed
				}
			}
		} catch (error) {
			console.error('Error during URL query parameter migration:', error);
		}
	}

	/**
	 * Migrates a single query hash string from old format to new format
	 * @param {string} queryHashString - JSON string of query hash
	 * @returns {string} - Migrated query hash string
	 */
	_migrateQueryHashString(queryHashString, isAdvanced = false) {
		try {
			let queryHash = JSON.parse(queryHashString);
			const queryHashArray = isAdvanced ? queryHash.all : queryHash;
			let migrated = false;

			// Find and migrate workspace_id conditions
			const workspaceIdQuery = queryHashArray?.find(hash => hash.condition === 'workspace_id');
			const workspaceValueType = typeof workspaceIdQuery?.value;
			if (workspaceValueType === 'string' || workspaceValueType === 'number') {
				workspaceIdQuery.value = [{id: workspaceIdQuery.value}];
				workspaceIdQuery.operator = 'is_in';
				migrated = true;
			}
			if (isAdvanced) {
				queryHash.all = queryHashArray;
			}

			return migrated ? jsonStringify(queryHash) : queryHashString;
		} catch (error) {
			// Return original string if parsing fails
			return queryHashString;
		}
	}
}
