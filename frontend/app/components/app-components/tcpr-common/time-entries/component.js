import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { getOwner } from '@ember/application';
import { inject as service } from '@ember/service';
import timeEntryCustomField from 'freshservice/models/fragments/time-entry/custom-field';
import { pluralize } from 'ember-inflector';

import { MarketplaceConstants, isMkpSupported } from 'freshservice/constants/marketplace-util';
import { MODULE_CONFIG, API_URLS } from 'freshservice/constants/common/time-entries';
import { TIME_ENTRY, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/tickets/details';
import { scrollToAccordionContainer } from 'freshservice/utils/common';
import fetchFieldsAndDefineCustomFragByType from 'freshservice/utils/define-custom-frag-by-type';
import { DATA_TYPES } from 'freshservice/constants/common/time-entries';

export default class AppComponentsTcprCommonTimeEntriesComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service agentsGroups;
	@service marketplaceAdapter;

	@tracked isContentLoaded = false;
	scrollToContainer = scrollToAccordionContainer;

	@action
	loadContent() {
		// this is used to load time entries only on accordion activate, once loaded, closing and reopening accordion will not load again
		this.isContentLoaded = true;
	}

	@tracked isTimeEntryFormOpen = false;
	@tracked formTriggerId = null;

	get model() {
		return this.args.model;
	}

	get parentModule() {
		return pluralize(this.args.module);
	}

	get timeEntriesWidgetId() {
		return WIDGET_ID_BY_NAME[TIME_ENTRY];
	}

	constructor() {
		super(...arguments);

		if (isMkpSupported(this.parentModule)) {
			// Restrict time-entry toggle mkp event for archived tickets
			if (!this.model.archived) {
				this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.toggle, this, this.mkpToggleTimeEntry);
			}
		}

		this.setupParentKbShortcutsContext();
	}

	setupParentKbShortcutsContext() {
		const serviceName = (this.parentModule === 'tickets') ? 'ticket-details' : 'pcr-details';
		let shortcutsService = getOwner(this).lookup(`service:keyboard-shortcuts.${serviceName}`);

		shortcutsService.context = {
			isAddTimeVisible: () => this.isTimeEntryFormOpen
		};
		// Note: shortcutsService.resetContext() --> will be invoked in the parent module component in its willDestroy() hook
	}

	// This handler will be executed when time entry container is not loaded
	// or toggle timer api is fired from app for timer that is not yet rendered due to pagination
	// In both the above cases, timer will be updated in backend and updated data will be reflected on rendering time entry in UI
	mkpToggleTimeEntry(options) {
		let timeEntryLoaded = this.store.peekRecord('time-entry', options.fieldValue);

		if (!this.isContentLoaded || !timeEntryLoaded) {
			if(options.field == 'timer' && options.fieldValue){
				let url = this.intl.formatMessage(API_URLS.mkpToggleTimer, {
					ticketId: this.model.displayId,
					timeEntryId: options.fieldValue
				});

				this.fetch.request(url, { method: 'PUT' });
			}
		}
	}

	@action
	openTimeEntryFormCB(modalTriggerId) {
		this.formTriggerId = modalTriggerId;
		this.isTimeEntryFormOpen = true;
	}

	@action
	closeTimeEntryFormCB() {
		this.isTimeEntryFormOpen = false;
		this.formTriggerId = null;
	}

	@(task(function* () {
		let fields = this.store.peekAll(`${MODULE_CONFIG.module}FormField`);
		yield this.agentsGroups.taskInstance;

		if(!fields.length) {
			yield fetchFieldsAndDefineCustomFragByType({
				module: MODULE_CONFIG.module,
				customFieldFragment: timeEntryCustomField,
				store: this.store,
				dataTypes: DATA_TYPES
			});
		}

	}).drop()) loadTimeEntryDependencies;

	willDestroy() {
		super.willDestroy(...arguments);

		if (isMkpSupported(this.parentModule)) {
			if (!this.model.archived) {
				this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.toggle, this, this.mkpToggleTimeEntry);
			}
		}
	}
}
