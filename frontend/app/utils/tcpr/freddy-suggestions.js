import { isITWorkspaceType } from 'freshservice/utils/workspace';

/**
 * Determines whether suggestions should be shown for a given model.
 *
 * This function checks various conditions related to the current account, user, and model to decide if suggestions should be displayed.
 *
 * @param {Object} model
 * @param {boolean} model.isSharedWithoutModuleAccess
 * @param {boolean} model.deleted
 * @param {boolean} model.spam
 * @param {boolean} model.isArchived
 * @param {string} model.workspaceId
 *
 * @returns {boolean}
 */
function ticketShowSuggestions(model) {
	const {
		isSharedWithoutModuleAccess,
		deleted,
		spam,
		isArchived,
		workspaceId,
	} = model;
	return this.currentAccount.hasFeature('predictive_intelligence') &&
		!isSharedWithoutModuleAccess &&
		!deleted &&
		!spam &&
		!isArchived &&
		!(
			isITWorkspaceType(this.workspaces.getWorkspaceObjectById(workspaceId)) &&
			this.currentUser.isBusinessAgent
		) &&
		(this.currentAccount.skipFreddyAddonCheck ||
			this.currentAccount.isFreddyCopilotEnabled ||
        this.currentAccount.hasFreddyMigrationEnterpriseAddon);
}

export { ticketShowSuggestions };
