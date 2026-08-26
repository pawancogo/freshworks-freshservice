import Component from '@glimmer/component';

import { action } from '@ember/object';
import { pluralize } from 'ember-inflector';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import { groupOptionsByWorkspace } from 'freshservice/utils/workspace';
import { getOwner } from '@ember/application';

import { FORM_DEFAULT_SELECTED_OPTIONS } from 'freshservice/constants/tickets/associations';

const DEBOUNCE_MS = 350;
const SEARCH_TERM_MIN_LENGTH = 2;
const SHOW_TEMPLATE = {
	problem: false,
	change: true,
	ticket: false,
	release: false
}

export default class AssociationsSideModalComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service router;
	@service moment;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service('freddy.addon') freddyAddons;

	@tracked newForm = true;
	@tracked newFormSchema = null;
	@tracked showConfirmationPopup = false;
	@tracked blackoutWindow;

	moduleService = null;

	constructor() {
		super(...arguments);
		this.moduleService = getOwner(this).lookup(`service:${pluralize(this.subModuleName)}`);
	}

	get subModuleName() {
		return this.args.config.subModuleName;
	}

	get isMultiWorkspaceMode() {
		return this.currentAccount.isMultiWorkspaceMode;	
	}

	get parentModel() {
		return this.args.config.parentModel;
	}

	// Module config hash is used to render the new form fields
	get config() {
		// common for both project and task so handled it explicitly
		if (this.subModuleName === 'project' || this.subModuleName === 'project-task') {
			return {
				...this.args.config,
				// used by newform, do not use internally
				module: this.subModuleName,
			}
		}

		return {
			...this.args.config,
			// used by newform, do not use internally
			module: this.subModuleName,
			parentModule: this.args.config.moduleName,
			enableTemplate: SHOW_TEMPLATE[this.subModuleName],
			moduleCapitalized: this.intl.moduleName(this.subModuleName, { capital: true }),
			defaultSelectedOptions: this.defaultSelectedOptions,
			fieldsMap: this.args.config?.fieldsMap || {},
			filterWorkspaceChoices: this.isMultiWorkspaceMode,
			workspacesToShow: this.workspacesToShow,
			fieldConfig: this.args.config?.fieldConfig || {}
		};
	}

	get defaultSelectedOptions() {
		let hasWorkspace = this.isMultiWorkspaceMode && this.currentUser.hasScopedAbilities([`create_${pluralize(this.subModuleName)}`], this.parentModel);

		if(hasWorkspace) {
			FORM_DEFAULT_SELECTED_OPTIONS['workspaceId'] = this.parentModel.workspaceId;	
		} else {
			delete FORM_DEFAULT_SELECTED_OPTIONS['workspaceId'];	
		}

		return {
			...FORM_DEFAULT_SELECTED_OPTIONS,
			subject: this.parentModel.subject,
			description: this.parentModel.description,
			dueBy: this.moment.moment().add(2, 'days') // problem specific
		}
	}

	get workspacesToShow() {
		return this.currentUser.getPrivilegedWorkspaces(`create_${pluralize(this.subModuleName)}`).map(ws => +(ws.id));
	}

	@(task(function* (term, templateOptions) {
		yield timeout(DEBOUNCE_MS);

		if (term.length < SEARCH_TERM_MIN_LENGTH) {
			return;
		}

		let templateData = yield this.store.query(`${this.subModuleName}-template`, {q: term});

		return templateOptions.results = this.currentAccount.isMultiWorkspaceMode ? groupOptionsByWorkspace(templateData, true)  : templateData;
	}).restartable()) searchTemplate;

	@action
	urlEndpoint(subModuleModel) {
		let parentId = this.parentModel.id;
		let parentModule = this.args.config.moduleName;

		if(this.args.config.multiple) {
			return `${pluralize(parentModule)}/${parentId}/${pluralize(this.subModuleName)}/associate`;
		}

		return `${pluralize(parentModule)}/${parentId}/${pluralize(this.subModuleName)}/${subModuleModel.id}`;
	}

	@action
	setNewForm(bool){
		this.newForm = bool;
	}

	@action
	handleConfirmationCancel() {
		this.showConfirmationPopup = false;
	}

	@action
	handleConfirmationSave() {
		this.showConfirmationPopup = false;
		this[`${this.args.config.subModuleName}ConfirmationSave`]?.();
	}

	@action
	changeConfirmationSave() {
		this.moduleService.triggerChangeSaveFromMatchingWindows();
	}

	@action
	async handleChangeMatchingWindows(modelSchema) {
		const matchingWindowRes = await this.moduleService.fetchMatchingWindowInfo(modelSchema);

		if (matchingWindowRes) {
			if (matchingWindowRes.blackout_found) {			
				this.blackoutWindow = {
					name: matchingWindowRes.blackout_window.name,
					id: matchingWindowRes.blackout_window.id
				};
				this.showConfirmationPopup = true;
			} else {
				this.moduleService.triggerChangeSaveFromMatchingWindows();
			}
		}

	}

	/**
	 * afterFormSubmit
	 *
	 * After submitting the change/problem new form,
	 * this callback will execute the linking the newly
	 * created item to this ticket module.
	 */
	@action
	afterFormSubmit(modalDialog, subModuleModel) {
		if(this.newForm) {
			const payload = this.freddyAddons.getTicketMetricsPayload(subModuleModel.id, 'similar_incident_suggester', 'associate_problem');
			this.freddyAddons.logMetricsApi.perform({ path: '/similar_incident_suggester/click', payload });
		}
		let body = this.args.config?.createConfig?.body;

		if(this.args.config.multiple) {
			body = { ...body, item_ids: [+subModuleModel.id] };
		} else {
			body = { ...body, type: 'link' };
		}

		// Added this Custom Association callback to handle the special case of associations (many to one) in Tickets Module
		if (this.args.handleCustomAssociation) {
			this.args.handleCustomAssociation(subModuleModel, false);
			return;
		}

		this.fetch.request(this.urlEndpoint(subModuleModel), { method: 'PUT', body })
		.then(() => {
			this.flashMessages.success(this.intl.t(`fs.common.modules.associations.${this.subModuleName}_created_and_linked`));
			this.linkAssociateItem(modalDialog, this.args.config.subModuleType || this.subModuleName, subModuleModel);
			document.getElementById(this.args.config.testId)?.focus();
		})
		.catch(error => {
			if (error.errors && error.errors[0].code === 'invalid_value') {
				this.flashMessages.danger(error.errors[0].message);
			} else {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		})
	}

	@action
	afterProjectSubmit(modalDialog, moduleName, newEntity, projectName, isNew) {
		let newItem;

		if (moduleName === 'project') {
			newEntity.body.users?.forEach((user) => {
				if (user.id === newEntity.body.project.owner_id) {
					newEntity.body.project['ownerName'] = user.name;
				}
			});
			newItem = newEntity.body.project;
			if(!isNew) this.flashMessages.success(this.intl.t('freshrelease.project_associated'));
		}

		if (moduleName === 'project-task') {
			newEntity.body.issue['projectName'] = projectName;
			newItem = newEntity.body.issue;
			if(!isNew) this.flashMessages.success(this.intl.t('freshrelease.task_associated'));
		}

		modalDialog.actions.toggleModal();
		this.projectCardListUpdate(newItem, moduleName);
		document.getElementById(this.args.config.testId)?.focus();
	}

	@action
	projectCardListUpdate(newItem, moduleName) {
		if(this.args.quickAction) {
			if ((this.router.currentRoute?.queryParams?.['current_tab'] !== 'associations')) {
				this.args.config?.switchToAssociationsTab?.();
			}
		}

		if(this.args.config?.associationCallbacks?.projectCardListUpdate) {
			this.args.config?.associationCallbacks?.projectCardListUpdate(newItem, moduleName);
		} else if(this.args.config?.projectCardListUpdate) {
			this.args.config?.projectCardListUpdate(newItem, moduleName);
		}
	}

	@action
	linkAssociateItem(modalDialog, moduleName, item) {
		if(this.args.quickAction) {
			if ((this.router.currentRoute?.queryParams?.['current_tab'] !== 'associations')) {
				this.args.config?.switchToAssociationsTab?.();
			}
		}

		if(this.config?.canLinkSubModuleToModel) {
			this.parentModel[this.subModuleName] = item;
		}

		if (this.args.config?.associationCallbacks?.linkAssociateItem) {
			this.args.config?.associationCallbacks?.linkAssociateItem(moduleName, item, this.args.config);
		} else {
			this.args.config?.linkAssociateItem?.(moduleName, item, this.args.config);
		}

		modalDialog.actions.closeModal();

		let trigger = document.getElementById(this.args.config.testId);

		if(trigger && !this.args.config.multiple) {
			trigger.classList.add('disabled');
			trigger.ariaDisabled = 'true'
		}

		trigger?.focus();
	}

	@action
	onTemplateChangeCallback(templateSelectionData) {
		const {
			entityData: model,
			templateModelData
		} = templateSelectionData;

		this.args.config.onTemplateChangeCallbackFn && this.moduleService[this.args.config.onTemplateChangeCallbackFn](model, templateModelData);
	}

	@action
	onBeforeSaveCallback(model) {
		this.args.config.onBeforeSaveCallbackFn && this.moduleService[this.args.config.onBeforeSaveCallbackFn](model);
	}


	@action
	cancelFormSubmit(modalDialog, modelSchema) {
		if (modelSchema) this.newFormSchema = modelSchema;
		modalDialog.actions.closeModal();
		return this.args?.cancelFormSubmit?.();
	}

	willDestroy() {
		this.newFormSchema?.rollbackAttributes();
		this.args.config.onDestroyCallbackFn && this.moduleService[this.args.config.onDestroyCallbackFn]();
	}
}
