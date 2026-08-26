import Service, { inject as service } from '@ember/service';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';

export default class MarketplaceAppsFilterService extends Service {
	@service currentAccount;

	get isMultiWorkspaceMode() {
		return this.currentAccount.isMultiWorkspaceMode;
	}
	filterWorkspaceApps(params) {
		let { apps, workspaceId, placeholder } = params;
		if (!this.currentAccount.workspace_level_app_installation_enabled) {
			return apps;
		}
		/** Filter apps based on workspaceIds for specific placeholders **/
		/** Convert workspaceId to a number for comparison — workspace ID is a string(ex: msp), but MKP sends it as a number.**/
		workspaceId = Number(workspaceId) || null;
		if (
			!workspaceId &&
			MarketplaceConstants.PLACEHOLDERS_REQUIRING_WORKSPACE_SELECTION.includes(placeholder) &&
			this.isMultiWorkspaceMode
		) {
			return [];
		}

		let isAccountAndWorkspaceLevelAppPlaceholder =
			MarketplaceConstants.APP_PLACEHOLDER_CATEGORIES.accountAndWorkspaceLevelAppPlaceholder.includes(
				placeholder
			);

		/** If the placeholder is in the account and workspace level category, filter apps based on workspaceId
    If the placeholder is not in the account and workspace level category, filter apps based on global installation **/
		apps = apps.filter((app) => {
			return (
				!app.appInstance.workspaceId ||
				(isAccountAndWorkspaceLevelAppPlaceholder &&
					app.appInstance.workspaceId === workspaceId)
			);
		});

		return apps;
	}

	/**
	 * Returns ticket top nav apps info: filtered count and whether to show the apps dropdown.
	 * @param {Array} apps - List of apps (e.g. ticketTopNavAppList)
	 * @param {string|number} workspaceId - Workspace id for filtering
	 * @returns {{ count: number, show: boolean }}
	 */
	getTicketTopNavAppsInfo(apps, workspaceId) {
		const params = {
			apps: apps || [],
			workspaceId,
			placeholder: 'ticket_top_navigation'
		};
		const wsApps = this.filterWorkspaceApps(params) || [];
		const count = wsApps.length;
		return { count, show: count === MarketplaceConstants.MAX_TOP_NAV_APPS_COUNT };
	}

	filterConnectorApps(apps) {
		const hasConnectorApp = apps.some((app) => {
			return window.CONNECTOR_APPS_IDS.includes(app.id);
		});
		if (hasConnectorApp && !this.currentAccount.hasFeature('connector_apps')) {
			apps = apps.filter((app) => {
				return !window.CONNECTOR_APPS_IDS.includes(app.id);
			});
		}
		return apps;
	}
}
