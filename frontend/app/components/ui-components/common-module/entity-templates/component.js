import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { action } from '@ember/object';
import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { assert } from '@ember/debug';

import { task, timeout } from 'ember-concurrency';
import { openUrl, copyAttributesOfFormFields } from 'freshservice/utils/common';
import ENV from 'freshservice/config/environment';
import { groupOptionsByWorkspace, getPrivilegedWsId } from 'freshservice/utils/workspace';
import { isBlank } from '@ember/utils';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { searchTemplates } from 'freshservice/utils/template-search-util';
import { TEMPLATE_SEARCH_STRATEGIES } from 'freshservice/constants/template-search-strategies';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { transformD42Response, fetchD42ConfigItems } from 'freshservice/utils/d42-ci-helper';

const TOTAL_SHARED_TEMPLATES = 800;

export default class UiComponentsCommonModuleEntityTemplatesComponent extends Component {
	@service store;
	@service intl;
	@service flashMessages;
	@service currentUser;
	@service currentAccount;
	@service fetch;
	@service('entity-templates') entityTemplatesService;

	@tracked recentTemplates = [];
	@tracked templatesList = [];
	@tracked groupTemplatesList = [];
	@tracked useWsOptionsComponent = false;
	@tracked metaData = {};
	@tracked canShowSearch = true;
	@extendForMSP(EXTENSION_TYPE.PARENT) showGlobalTemplates = false; // Show Global Templates option
	@extendForMSP(EXTENSION_TYPE.PARENT) restrictOtherWorkspacesTpl = false; // if true, don't show recent templates from other workspaces
	@extendForMSP(EXTENSION_TYPE.PARENT) templateSearchStrategy = TEMPLATE_SEARCH_STRATEGIES.SEARCH_BY_TEMPLATE_NAME; // Search strategy (ITSM by default)

	constructor() {
		super(...arguments);
		this.validateParams();
		this.fetchTemplates();
	}

	get templateModelName() {
		return `${this.args.module}-template`;
	}

	get canShowTemplate() {
		return !this.templatesList.length && this.currentUser.hasAbility(`manage_${this.args.module}_templates`) && this.metaData?.max_template_count < TOTAL_SHARED_TEMPLATES;
	}

	get workspacesToShow() {
		return this.args.workspacesToShow || [];
	}

	get filterWorkspaceTemplates() {
		return this.args.filterWorkspaceTemplates;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get fetchTemplateQueryParam() {
		return this.args.fetchTemplateQueryParam;
	}

	validateParams() {
		// Assert mandatory params
		assert(
			'Module name is required to fetch the templates list and recently used templates',
			isPresent(this.args.module)
		);

		// we need to make sure selectedTemplate property exists or not only, it can be null also and so we cannot check with isPresent util
		assert(
			'Selected Template is required which will be used to update selected value of template dropdown',
			('selectedTemplate' in this.args)
		);
		assert(
			'On Template Initiated callback is required so that parent component can use this event to update selected template property',
			isPresent(this.args.onTemplateTaskInitiated)
		);
	}

	async fetchTemplates() {
		const fetchTemplateArgs = this.fetchTemplateQueryParam || {};
		this.templatesList = await this.store.query(this.templateModelName, fetchTemplateArgs);
		this.useWsOptionsComponent = false
		// If ESM is enabled
		if (this.currentAccount.isMultiWorkspaceMode) {
			if(this.templatesList.length) {
				this.groupTemplatesList = groupOptionsByWorkspace(this.templatesList, true);

				if(this.filterWorkspaceTemplates) {
					this.groupTemplatesList	= this.groupTemplatesList.filter(
						(template) => this.workspacesToShow.includes(+(template.workspace?.id))
					);
				}

				if(this.showGlobalTemplates) {
					// Find the global workspace group and set showTemplateSection to true (only one global group expected)
					const globalGroup = this.groupTemplatesList?.find(group => group.workspace && group.workspace.isGlobal);
					if (globalGroup) {
						globalGroup.showTemplateSection = true;
					}
				}

				this.useWsOptionsComponent = !!this.groupTemplatesList?.length;
			} else {
				this.groupTemplatesList = this.templatesList;
			}
		}

		this.metaData = this.templatesList.get('meta');
		this.canShowSearch = isPresent(this.templatesList);
		this.validateRecentTemplatesList();
	}

	validateRecentTemplatesList() {
		let recentTemplates = this.entityTemplatesService.getRecentTemplates(this.templateModelName);
		this.recentTemplates = [];

		recentTemplates.forEach(recentTemplateId => {
			let rTemplate = this.templatesList.findBy('id', recentTemplateId);
			if (rTemplate) {
				let recentTemplateObj = {
					id: rTemplate.id,
					name: rTemplate.name
				}

				// If parent workspace is available, only show recent templates for that workspace or global.
				const parentWorkspaceId = +(this.args?.parentWorkspaceId);
				if (this.restrictOtherWorkspacesTpl && parentWorkspaceId) {
					const templateWorkspaceId = +(rTemplate.workspace?.id);
					if (templateWorkspaceId !== GLOBAL_WORKSPACE_DISPLAY_ID && templateWorkspaceId !== parentWorkspaceId) {
						return; // skip templates from other workspaces
					}
				}

				if (this.currentAccount.isMultiWorkspaceMode && this.filterWorkspaceTemplates && !this.workspacesToShow.includes(+rTemplate.workspace.id)) {
					return;
				}

				this.recentTemplates.push(recentTemplateObj);
			} else {
				this.entityTemplatesService.removeRecentTemplate(this.templateModelName, recentTemplateId);
			}
		});
	}

	@action
	applyTemplate(selectedTemplate) {
		if (selectedTemplate) {
			selectedTemplate = this.templatesList.findBy('id', selectedTemplate.id);
		} else {
			let isKeyboardUser = document.body.classList.contains('keyboard-user');
			if (isKeyboardUser) {
				// When Template is cleared, Focus the templates dropdown
				document.querySelector('.entity-template .ember-basic-dropdown .ember-power-select-trigger input')?.focus();
			}
		}
		this.onTemplateUpdate(selectedTemplate);
	}

	@action
	onTemplateUpdate(selectedTemplate) {
		let taskInstance = this.updateTicketDetails.perform(selectedTemplate?.id);
		if (this.args.onTemplateTaskInitiated) {
			this.args.onTemplateTaskInitiated(taskInstance, selectedTemplate);
		}
	}

	@action
	createNewTemplate() {
		this._openCreateTemplateUrl(+this.args.workspaceId, false);
	}

	@action
	canShowCreateOption(searchKeyword, options) {
		return !options.length && this.currentUser.hasAbility(`manage_${this.args.module}_templates`) && this.metaData?.max_template_count < TOTAL_SHARED_TEMPLATES;
	}

	@(task(function* (templateId) {
		let entityData, _templateModelData;
		if (templateId) {
			try {
				let entityTemplateModelData = yield this.store.findRecord(this.templateModelName, templateId, { reload: true });

				_templateModelData = entityTemplateModelData.templateData;

				let templateData = this.store.createRecord(this.args.module);

				let fields = yield this.args.getWorkspaceFields(_templateModelData.workspaceId);

				entityData = copyAttributesOfFormFields(_templateModelData, templateData, fields, {
					skipHiddenFields: true
				});
				entityData.sharedAttachmentIds = _templateModelData.attachments?.map((attachment) => attachment.id);
				
				if (this.currentAccount.isD42Enabled && 
				    (_templateModelData.deviceIds?.length || _templateModelData.assetIds?.length || 
				     _templateModelData.resourceIds?.length || _templateModelData.businessappIds?.length)) {
					const response = yield this.fetchD42Cis(_templateModelData);
					entityData.assets = response ? transformD42Response(response) : A([]);
					entityData.deviceIds = _templateModelData.deviceIds || A([]);
					entityData.assetIds = _templateModelData.assetIds || A([]);
					entityData.resourceIds = _templateModelData.resourceIds || A([]);
					entityData.businessappIds = _templateModelData.businessappIds || A([]);
				} else {
					entityData.assets = _templateModelData.assets;
				}

				let cloudFiles = _templateModelData.cloudFiles;
				if (isPresent(cloudFiles)) {
					let cloudFilesCopy = cloudFiles.map(cf => cf.copy()).toArray();
					entityData.cloudFiles.pushObjects(yield Promise.all(cloudFilesCopy));
				}

				entityData.attachments = A([]);
				entityData.departmentName = _templateModelData.departmentName; // When department is autocomplete field we need department name as well
			} catch {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		} else {
			yield timeout(0);
		}
		if (this.args.onTemplateSelected) {
			// For clear template -> templateId would be null. Hence using templateId to identify if apply or clear template is performed
			this.args.onTemplateSelected({
				entityData, 
				templateModelData: _templateModelData, 
				isClearAction: !templateId,
				templateId
			});
		}

		// Since this data is part of template data and not intended for ember store purposes, we need to unload from store at the end
		_templateModelData?.unloadRecord();

	}).restartable())
	updateTicketDetails;

	searchMultiWorkspaceTemplateList(term, templateOptions) {
		const matchedOptions = searchTemplates(this.templateSearchStrategy, term, templateOptions);

		this.useWsOptionsComponent = !!matchedOptions?.length;
		return templateOptions.results = matchedOptions;
	}

	@action
	onSearch(term, templateOptions) {
		if (this.currentAccount.isMultiWorkspaceMode) {
			let matchedOptions;
			if(this.templateModelName === 'change-template' && this.templatesList.length >= 30 && !this.fetchTemplateQueryParam) {
				matchedOptions = this.args.onSearch(term, templateOptions);

				this.useWsOptionsComponent = !!matchedOptions?.length;

				return matchedOptions;
			} else {
				return this.searchMultiWorkspaceTemplateList(term, templateOptions);
			}
		} else {
			if ((this.templateModelName === 'change-template') && this.templatesList.length >= 30 && !this.fetchTemplateQueryParam) {
				return this.args.onSearch(term, templateOptions);
			}

			let matchedOptions = templateOptions.options.filter((o) => o.name.toLowerCase().includes(term.toLowerCase()));
			return templateOptions.results = matchedOptions;
		}
	}

	@action
	inputValue(result) {
		if(isBlank(result)) {
			this.useWsOptionsComponent = !!this.groupTemplatesList?.length;
		}
	}

	_openCreateTemplateUrl(workspaceId, includeGlobal) {
		this.useWsOptionsComponent = !!this.groupTemplatesList?.length;
		let allowedWorkspaces = this.currentUser.userData.privileged_workspaces[`manage_${this.args.module}_templates`] || [];
		let workspaceID = getPrivilegedWsId(workspaceId, allowedWorkspaces, includeGlobal);
		let url = `${ENV.workspacePath}${workspaceID}/admin/${this.args.module}_templates/new`;
		openUrl(url, 0, true);
	}

	async fetchD42Cis(templateData) {
		try {
			return await fetchD42ConfigItems(this.fetch, templateData);
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			return A([]);
		}
	}
}
