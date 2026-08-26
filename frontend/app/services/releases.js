import { tracked } from '@glimmer/tracking';
import Evented from '@ember/object/evented';
import { inject as service } from '@ember/service';

import PcrStorageService from 'freshservice/services/pcr-storage';
import { MODULE_CONFIG } from 'freshservice/constants/releases/module-config';

/**
 * @extends PcrStorageService
 * @description
 * - All Storage (local or session) related operations are inherited from 'PcrStorageService'
 * - This service will contain only minor type of handlings
 */
export default class ReleasesService extends PcrStorageService.extend(Evented) {
	@service currentUser;

	// Added to track Opened dropdown to close when hover card opens
	listDropdown = null;
	legacyHasUnSavedFilter = false;

	// To close other subject hover card while SPACE is pressed
	subjectCellCard = null;

	@tracked isViewLoading = false;

	hasEmberReleaseEnabled = true;

	// it will set listDropdown when dropdown opens and destroy when dropdown closes.
	set listDropdownValue(dropdown) {
		this.listDropdown = dropdown;
	}

	get subjectCellCardComponentRef() {
		return this.subjectCellCard;
	}

	// it will set subjectCellCard when subject cell opens and destroy when it closes.
	set subjectCellCardComponentRef(subjectCellRef) {
		this.subjectCellCard = subjectCellRef;
	}

	constructor() {
		super(...arguments);
		super.setModuleConfig(MODULE_CONFIG);
	}

	// placeholder callback used in "tpcr/list" component for reload models flow
	updateHeaders() { }

	// Invoked from details page flows to trigger a
	// confirmation modal to update work start & end dates, during completion
	// 		1. Quick action -`mark as completed`
	// 		2. Property form - `Status` field value change to `Completion`
	triggerCompletionConfirmationFlow(model, actions) {
		let { next, rollback } = actions;
		this.trigger('completionConfirmationFlow', model, { next, rollback });
	}
}
