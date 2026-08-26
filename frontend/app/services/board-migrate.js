import Service, { inject as service } from '@ember/service';
import { jsonStringify } from 'freshservice/utils/common';
import { storageFor } from 'ember-local-storage';
import { MODULE_CONFIG } from 'freshservice/constants/board/module-config';

/**
 * Service responsible for migrating board-related data structures
 * Handles migration of workspace query hash formats in localStorage for boards
 * Boards use storage-based filtering, not URL parameters
 */
export default class BoardMigrateService extends Service {
	@service currentAccount;
	@service currentUser;

	@storageFor('module-view/interface') moduleViewStorage;

	/**
	 * Main migration entry point for boards
	 * Runs all necessary migrations for boards
	 */
	migrate() {
		return new Promise((resolve) => {
			try {
				this.migrateWorkspaceQueryHash();
			} catch (error) {
				console.error('Failed to migrate workspace query hash:', error);
			} finally {
				resolve();
			}
		});
	}

	/**
	 * Migrates workspace query hash stored in board localStorage
	 * Converts string workspace IDs to array format for multi-select support
	 * Boards store their filters in localStorage, not URL parameters
	 */
	migrateWorkspaceQueryHash() {
		if (!this.currentAccount.hasTempFeature('msp_ws_multi_select')) {
			return;
		}

		// Get board query hash from localStorage
		const boardQueryHashString = this.moduleViewStorage.get(MODULE_CONFIG.queryHashKey);
		if (!boardQueryHashString) {
			// No stored query hash, set migration as completed
			return;
		}

		try {
			const boardQueryHash = JSON.parse(boardQueryHashString);

			let migrated = false;

			// Find and migrate workspace_id conditions in board filters
			const workspaceIdQuery = boardQueryHash?.find(hash => hash.condition === 'workspace_id');
			const workspaceValueType = typeof workspaceIdQuery?.value;
			if (workspaceValueType === 'string' || workspaceValueType === 'number') {
				workspaceIdQuery.value = [{id: workspaceIdQuery.value}];
				workspaceIdQuery.operator = 'is_in';
				migrated = true;
			}

			// Save migrated board query hash back to localStorage and set migration flag
			if (migrated) {
				this.moduleViewStorage.set(MODULE_CONFIG.queryHashKey, jsonStringify(boardQueryHash));
			}
		} catch (error) {
			console.warn('Failed to parse board query hash for migration:', error);
		}
	}
}
