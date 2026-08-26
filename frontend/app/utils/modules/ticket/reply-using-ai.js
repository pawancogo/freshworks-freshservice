export default class ReplyUsingAiUtils {
	static featureFlag = 'mee_reply_using_ai';

	/**
	 * Oct 2025 ERM flag for new TRS feature
	 * @returns true if feature flag ON
	 */
	static hasFeatureFlag(currentAccount) {
		return currentAccount.hasTempFeature(this.featureFlag);
	}

	/**
	 * Determines if user has TRS scoped abilities based on Freddy Copilot and user permissions
	 *
	 * @param {Object} currentAccount - Current account global service
	 * @param {Object} currentUser - Current user global service
	 * @param {Object} ticketModel - Ticket's main model
	 * @returns {boolean} Whether the user has TRS scoped abilities (to show reply using ai permission check)
	 */
	static getUserHasTRSScopedAbilities(currentAccount, currentUser, ticketModel) {
		return currentAccount.isFreddyCopilotEnabled &&
			(
				currentUser.hasScopedAbilities(['reply_suggester'], ticketModel) ||
				currentUser.hasAbility('freddy_co_pilot', ticketModel.workspaceId)
			);
	}

	/**
	 * Determines if the user has permission to use Reply Using AI (TRS) feature
	 *
	 * @param {Object} currentAccount - The current account object
	 * @param {boolean} userHasTRSScopedAbilities - Whether user has TRS scoped abilities
	 * @param {boolean} userHasCopilotForWorkspace - Whether user has copilot for workspace
	 * @param {boolean} isTicketActive - Ticket is not spam, deleted or archived (no need for reply suggestion)
	 * @returns {boolean} Whether the user has permission to use Reply Using AI
	 */
	static getHasPermission({
		currentAccount,
		userHasTRSScopedAbilities = false,
		userHasCopilotForWorkspace = false,
		isTicketActive = true,
	}) {
		if (!isTicketActive) {
			return false;
		}

		const hasPermissionByToggle = currentAccount.isResponseSuggesterEnabled; // Toggle from Freddy settings page
		const hasPermissionBySkip = currentAccount.skipFreddyAddonCheck; // Skip flags and show directly for certain accounts
		const hasPermissionByScope =
			userHasTRSScopedAbilities || userHasCopilotForWorkspace; // Skip flags and show directly for certain role scopes

		return (hasPermissionByToggle && (hasPermissionByScope || hasPermissionBySkip));
	}
}
