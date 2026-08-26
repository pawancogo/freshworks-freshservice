import Component from '@glimmer/component';

import { action } from '@ember/object';

import { getMoreActionsConfig } from 'freshservice/utils/tcpr/common';
import { MODULE_CONFIG } from 'freshservice/constants/releases/module-config'
import { inject as service } from '@ember/service';

export default class ModuleReleasesDetailsQuickActionsComponent extends Component {
	@service currentAccount;
	moduleConfig = MODULE_CONFIG;

	prevItemKey = 'fs.common.modules.quick_actions.adjacent_items.prev_release';
	nextItemKey = 'fs.common.modules.quick_actions.adjacent_items.next_release';

	get canShowMoreActions() {
		return Object.values(this.moreConfig).includes(true);
	}

	get moreConfig() {
		return {
			...getMoreActionsConfig({
				permissions: this.args.permissions,
				isMultiWsMode: this.currentAccount.isMultiWorkspaceMode,
				canViewTimeEntries: this.args.canViewTimeEntries,
				isDeletedEntity: this.args.isDeletedRelease,
				isClosedEntity: this.args.isClosedRelease,
			}),
			labelTextKeys: {
				close: 'fs.releases.details.mark_as_completed'
			},
			canPrint: false
		}
	}

	@action
	navigateRelease(navigateToId) {
		this.args.reRouteModel(navigateToId);
	}
}
