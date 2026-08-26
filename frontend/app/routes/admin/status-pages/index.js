import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { getWorkspaceIdFromPath } from 'freshservice/utils/workspace';
import { navigateToReactRoute } from 'freshservice/utils/routes';

export default class StatusPagesIndexRoute extends Route {
	@service currentAccount;

	get workspaceId() {
		return getWorkspaceIdFromPath() ?? this.currentAccount.currentWorkspaceId;
	}

	beforeModel(transition) {
		transition.abort();
		
		// Get transition info from query params
		const transitionFrom = transition?.to?.queryParams?.transition_from;
		// Construct React path with transition info if it exists
		const base = `ws/${this.workspaceId}/admin/status-pages`;
		const reactPath = transitionFrom
			? `${base}?transition_from=${encodeURIComponent(transitionFrom)}`
			: base;
		
		navigateToReactRoute(reactPath);
	}
}