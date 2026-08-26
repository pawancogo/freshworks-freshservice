import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { run } from '@ember/runloop';

import translatePaths from 'freshservice/utils/translate-path-value';
import { checkAllImagesAreLoaded } from 'freshservice/utils/common';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';
import { CHANGE_EXCLUDED_FIELDS, CHANGE_DETAILS_FIELDS_MAP, CHANGE_EDIT_FORM } from 'freshservice/constants/changes/change-property';
import { DEFAULT_ENTITY_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/details/default';

export default class ModulePrintChangeComponent extends Component {

	@service currentAccount;
	@service intl;
	@service permissionManager;

	@tracked areAllDependenciesLoaded = false;
	@tracked showPlanningFields = false;

	opts = {
		moduleConfig: MODULE_CONFIG,
		abilities: {
			canView: ['view_changes'],
			canPerformBulkAction: ['edit_changes', 'delete_changes'],
			canEdit: ['edit_changes'],
			canDelete: ['delete_changes'],
			canCreateAndUpdateView: ['view_changes'],
		},
		formConstants: {
			excludedFields: CHANGE_EXCLUDED_FIELDS,
			fieldsMap: CHANGE_DETAILS_FIELDS_MAP,
			fieldConfig: DEFAULT_ENTITY_FIELD_CONFIG,
			formType: CHANGE_EDIT_FORM
		},
	};

	permissions = this.permissionManager.getManager(this.opts.moduleConfig.module).computePermissions({
		model: this.model,
		page: 'details'
	});

	config =  {
		module: this.opts.moduleConfig.module,
		excludedFields: this.opts.formConstants?.excludedFields,
		fieldsMap: this.opts.formConstants?.fieldsMap,
		fieldConfig: translatePaths(this.opts.formConstants?.fieldConfig, this.intl),
		editable: this.permissions.canEdit,
		formType: this.opts.formConstants?.formType
	};

	dependencies = {
		properties: false,
		assets: this.currentAccount.isD42Enabled ? true : !this.currentAccount.hasFeature('cmdb'), // only block on assets if D42 is disabled
		cmdb: this.currentAccount.isD42Enabled ? false : true, // only block on cmdb if D42 is enabled
		planning: false,
		approvals: false
	};

	get model() {
		return this.args.model;
	}

	@action
	setDependencyAsLoaded(dependencyName) {
		this.checkPlanningFieldsShow(dependencyName);
		this.dependencies[dependencyName] = true;
		this.checkIsAllDependenciesAreLoaded();
	}

	checkPlanningFieldsShow(dependencyName) {
		if(!this.showPlanningFields) {
			// Load Planning section after properties section was loaded, since it depends on change form fields
			this.showPlanningFields = dependencyName === 'properties';
		}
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
