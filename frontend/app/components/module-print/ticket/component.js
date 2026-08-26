import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { run } from '@ember/runloop';
import { checkAllImagesAreLoaded } from 'freshservice/utils/common';

import translatePaths from 'freshservice/utils/translate-path-value';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { TICKET_DETAILS_FIELDS_MAP, TICKET_EXCLUDED_FIELDS } from 'freshservice/constants/tickets/ticket-property';
import { TICKET_DETAILS_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/details/ticket';
import { RESOLUTION_NOTES_FIELD } from 'freshservice/constants/tickets/details';

export default class ModulePrintTicketComponent extends Component {

	@service currentAccount;
	@service currentUser;
	@service intl;
	@service('tickets') ticketsService;

	@tracked areAllDependenciesLoaded = false;
	@tracked brExecutedOnDNFSFields = false;

	config = {
		module: MODULE_CONFIG.module,
		excludedFields: TICKET_EXCLUDED_FIELDS,
		fieldsMap: TICKET_DETAILS_FIELDS_MAP,
		fieldConfig: translatePaths(TICKET_DETAILS_FIELD_CONFIG, this.intl),
		editable: !this.model.archived && this.editPermission
	};

	dependencies = {
		properties: false,
		requestedItems: !(this.currentAccount.hasFeature('service_catalog') && this.model.isServiceRequest),
		assets: this.currentAccount.isD42Enabled ? true : !this.currentAccount.hasFeature('cmdb'), // only block on assets if D42 is disabled
		cmdb: this.currentAccount.isD42Enabled ? false : true, // only block on cmdb if D42 is enabled
		approvals: !this.model.isServiceRequest,
		comments: false
	};

	resolutionNotesField = RESOLUTION_NOTES_FIELD(this.intl);

	get model() {
		return this.args.model;
	}

	get editPermission() {
		return this.currentUser.hasScopedAbilities(['edit_ticket_properties'], this.model);
	}

	constructor() {
		super(...arguments);
		this.ticketsService?.dynamicNFSFields?.setDynamicNFSFieldValue(this.resolutionNotesField);
	}

	@action
	setDependencyAsLoaded(dependencyName) {
		this.dependencies[dependencyName] = true;
		if(dependencyName === 'properties') {//Once BR is executed from property comp, dynamic NFS fields will have updated fieldStates
			this.brExecutedOnDNFSFields = true;
		}
		this.checkIsAllDependenciesAreLoaded();
	}

	@action 
	async checkIsAllDependenciesAreLoaded() {
		const areAllDependenciesLoaded = Object.values(this.dependencies).every(Boolean);
		if(areAllDependenciesLoaded) {
			await checkAllImagesAreLoaded('#print-content-section img');
			this.areAllDependenciesLoaded = true;
			run.next(() => { window.print(); });
		}
	}
}
