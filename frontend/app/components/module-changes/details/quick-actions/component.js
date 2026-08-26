import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';

import { getMoreActionsConfig } from 'freshservice/utils/tcpr/common';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config'
import { CHANGE_STATUS_ID_BY_VALUE } from 'freshservice/constants/changes/common';

export default class ModuleChangesDetailsQuickActionsComponent extends Component {
	@service currentAccount;
	@service('changes') changesService;

	moduleConfig = MODULE_CONFIG;

	get canShowMoreActions() {
		return Object.values(this.moreConfig).includes(true);
	}

	get nextPossibleStatusStates() {
		return this.changesService.updatedStatusStatesByBR || this.changesService.nextPossibleStatusStates;
	}

	get isCloseBtnDisabled() {
		return this.args.model?.closeBtnDisabled;
	}

	get moreConfig() {
		return getMoreActionsConfig({
			permissions: this.args.permissions,
			isMultiWsMode: this.currentAccount.isMultiWorkspaceMode,
			canViewTimeEntries: this.args.canViewTimeEntries,
			isDeletedEntity: this.args.isDeletedChange,
			isClosedEntity: this.isCloseBtnDisabled ? false : this.args.isClosedChange,
			canShowCloseBtn: this.nextPossibleStatusStates ? this.nextPossibleStatusStates.some?.(state => +state.id === +CHANGE_STATUS_ID_BY_VALUE['CLOSED']) : true
		});
	}

	@action
	navigateChange(navigateToId) {
		this.args.reRouteModel(navigateToId);
	}

	getAdjacentItems(resp = {}) {
		return {
			nextItem: resp?.next_item,
			previousItem: resp?.previous_item
		};
	}
}
