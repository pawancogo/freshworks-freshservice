import Component from '@glimmer/component';
import translatePaths from 'freshservice/utils/translate-path-value';

import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from "@ember/service";
import { TEMPLATE_TYPES } from 'freshservice/constants/workspace/common';
import { PREBUILT_TEMPLATES, PAGE_SIZE, PREBUILT_TEMPLATE_HEADING, WORKSPACE_TEMPLATE_ORDER, PREVIEW_IMAGE_URL } from 'freshservice/constants/app-components/project';

const PROJECT_CATEGORY_FEATURE_LIST = {
	0: ['freshrelease.sprints', 'freshrelease.test_cases', 'freshrelease.bug_tracking', 'freshrelease.version_tracking'],
	1: ['freshrelease.task_lists', 'freshrelease.kanban_board', 'freshrelease.time_tracking', 'freshrelease.workflows']
}

export default class ModuleItilCommonProjectTemplateModalComponent extends Component {
	template_tabs = [{ 'name' : 'prebuilt_templates'}, { 'name' : 'custom_templates' }];
	prebuiltTemplates = PREBUILT_TEMPLATES;
	emptyMessage = this.intl.t('freshrelease.templates.empty_list');
	workspaceTemplateOrder = WORKSPACE_TEMPLATE_ORDER[this.currentWorkspace];

	@service intl;
	@service fetch;
	@service infinity;
	@service workspaces;
	@service flashMessages;
	@service('project') projectService;
	@service currentUser;
	@service currentAccount;

	@tracked customTemplates;
	@tracked preview = false;
	@tracked currentTemplate;

	constructor() {
		super(...arguments);
		translatePaths(this.prebuiltTemplateHeadings, this.intl);
		translatePaths(this.prebuiltTemplates, this.intl);
	}

	get currentWorkspace(){
		let templateType = this.workspaces.primaryWorkspace?.templateType || TEMPLATE_TYPES.it;
		return this.currentAccount.isEsmCloudType || this.currentUser.isBusinessAgent ? (templateType ===  TEMPLATE_TYPES.it ? TEMPLATE_TYPES.hr : templateType) : templateType;
	}

	get prebuiltTemplateHeadings() {
		let templatesHeading = Object.assign({}, PREBUILT_TEMPLATE_HEADING);
		if (this.args.hideITTemplates) {
			// delete itOperation template for the business agent
			delete templatesHeading.itOperations
		}

		return templatesHeading;
	}

	get customTemplateParams() {
		return {
			perPage: PAGE_SIZE,
			store: this.projectService,
			storeFindMethod: 'fetchCustomTemplates'
		}
	}

	get previewImageUrl() {
		return PREVIEW_IMAGE_URL[this.currentTemplate.icon];
	}

	get configs() {
		return PROJECT_CATEGORY_FEATURE_LIST[this.currentTemplate.project_category];
	}

	// task to fetch custom templates
	@task(function* () {
		try {
			return yield this.infinity.model('project', this.customTemplateParams);
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).restartable() fetchCustomTemplates;

	@action
	onInfinityLoadTemplates(model) {
		this.infinity.infinityLoad(model);
	}

	@action
	previewTemplate(template) {
		this.preview = true;
		this.currentTemplate = template;
	}

	@action
	closeSlider() {
		this.preview = false;
		this.args.closeSlider();
	}
}
