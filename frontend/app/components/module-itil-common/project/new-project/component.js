import moment from 'moment';
import Component from '@glimmer/component';
import TimeUtil from 'freshservice/utils/time-util';
import camelize from 'freshservice/utils/snakecase-camelcase';
import JSONtoQueryString from 'freshservice/utils/json-to-querystring';

import { isEmpty } from '@ember/utils';
import { dasherize } from '@ember/string';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { task, timeout } from 'ember-concurrency';
import { inject as service } from "@ember/service";
import { URLS, PROJECT_CATEGORY, getResourceType } from 'freshservice/constants/app-components/project';

const POLL_WINDOW = 5 * 1000; // ms
const BLANK_PROJECT = 'blank-project';
const EXHAUST_COUNT = 50;
const ACTIVE_STATE = 'Active';

const hashVariableNames = {
	'ownerEmail': 'owners',
	'userEmails': 'members'
}

const DEBOUNCE_MS = 350;

export default class ModuleProjectNew extends Component {
	@service store;
	@service fetch;
	@service intl;
	@service router;
	@service moment
	@service currentAccount;
	@service flashMessages;
	@service currentUser;
	@service('project') projectService;

	currentDate = new Date();
	slackCollabEnabled;
	businessCategory = PROJECT_CATEGORY.BUSINESS;
	@tracked channelId;
	@tracked channelName;
	@tracked selectedChannel;
	@tracked showSlackField = false;
	@tracked recentSearchResult = null;
	@tracked searchEnabled = false;

	@tracked newChannel = true;
	@tracked selectedTemplate = null;
	@tracked selectedCategory = '1';
	@tracked selectedPublicWorkspace = '1';
	@tracked isLoading = false;
	@tracked currentTemplateType = BLANK_PROJECT;
	@tracked isTemplateSliderOpen = false;
	@tracked isCustomTemplate = false;
	@tracked onChangeTemplate = false;
	@tracked didInitWithTemplate = false;

	constructor() {
		super(...arguments);
		this.createRecord();
		this.initSelectedTemplate();
		this.fetchFormOptions.perform();
		this.modelSchema.set('projectManager', this.currentUserObject);
	}

	createRecord() {
		this.modelSchema = this.store.createRecord('project', this.args.config.defaultSelectedOptions);
	}

	get dateFieldOptions() {
		let currentYear = this.currentDate.getFullYear();
		let currentMonth = this.currentDate.getMonth();

		return {
			dateFormat: this.currentAccount.accountDateFormat,
			allowClear: false,
			startYear: currentYear,
			endYear: (currentYear + 10),
			startMonth: currentMonth
		}
	}

	get showProductCategory() {
		return !(this.currentAccount.isEsmCloudType || this.currentUser.isBusinessAgent);
	}

	get memberSuggestUrl() {
		let userScope = this.modelSchema.isSoftware ? 'all_active_non_business_users' : 'include_guests'
		return `/api/_/${URLS.suggestReporter}?scope=${userScope}`;
	}

	get currentUserObject() {
		return {
			'name': `${this.currentUser.userName} (${this.intl.t('fs.common.me')})`,
			'email': this.currentUser.userEmail,
			'business': this.currentAccount.isEsmCloudType ||  this.currentUser.isBusinessAgent
		}
	}

	get resourceType() {
		return getResourceType(this.args.parentModel, this.args?.moduleName);
	}

	async initSelectedTemplate() {
		let { templateId } = this.args.config;
		if(!templateId) {
			return;
		}
		this.didInitWithTemplate = true;
		let response = await this.projectService.findTemplateById(templateId);
		if(response) {
			this.currentTemplateType = 'template-project';
			this.useTemplate(response.template, response.isCustomTemplate)
		}
	}

	userParams(scopeData, query = "") {
		return JSONtoQueryString({
			"placeholder":{
				"query": query,
				"scope": scopeData
			}
		});
	}

	handleProjectSubmit(newEntity) {
		if (this.args.newPage) {
			this.isLoading = true;
			this.scheduleProjectReadyPoll(newEntity.body.project.id, 1);
		} else {
			// the last boolean true is passed to the parent component to convey that this is a newly created record
			this.args?.saveCallback?.('project', newEntity, null, true)
			this.flashMessages.success(this.intl.t('freshrelease.project_associated'));
		}
	}

	scheduleProjectReadyPoll(projectID, remainingStatusCheckCount) {
		setTimeout(()=> {
			this.isProjectReady(projectID, remainingStatusCheckCount);
		}, POLL_WINDOW)
	}

	isProjectReady(projectID, fetchCount) {
		this.fetch.request(`${URLS.fetchProject}?placeholder[id]=${projectID}`, {
			method: 'GET'
		}).then((response) => {
			let { project } = response.body;
			if(project.state === ACTIVE_STATE) {
				this.isLoading = false;
				this.flashMessages.success(this.intl.t('freshrelease.project_created'));
				this.router.transitionTo('projects.boot', `ws/${project.key}`);
			} else if(fetchCount === EXHAUST_COUNT) {
				this.isLoading = false;
				this.flashMessages.danger(this.intl.t('freshrelease.please_try_again_project_create'));
			} else {
				this.scheduleProjectReadyPoll(projectID, ++fetchCount);
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}

	templateDescriptionContent(description) {
			if (!description) {
					return false;
			} else {
					let eleNode = document.createElement('div');
					eleNode.innerHTML = description;
					return eleNode.textContent || false;
			}
	}

	@action
	setNewChannel(bool) {
		this.newChannel = bool;

		if (!this.newChannel) {
			this.channelName = '';
		} else {
			this.channelName = dasherize(this.modelSchema.name);
		}
	}

	@action
	toggleShowSlackField(showField) {
		this.showSlackField = !showField;

		if (this.showSlackField) {
			this.channelName = dasherize(this.modelSchema.name);
		}
	}

	@action
	onUpdateChannel(slack) {
		this.channelName = slack.text;
		this.channelId = slack.id;
		this.selectedChannel = slack;
	}

	@(task(function* () {
		let slackCollab = yield this.fetch.request(URLS.slackCollaborationUrl, { method: 'GET' });
		this.slackCollabEnabled = slackCollab.collab_enabled;

		return {
			'slack': slackCollab
		}
	}).drop()) fetchFormOptions;

	@(task(function* (term) {
		yield timeout(DEBOUNCE_MS);

		let templateList = { 'projects': [] };

		let scope = (this.currentAccount.isEsmCloudType || this.currentUser.isBusinessAgent) ? 'business_templates' : 'templates';
		let templateListURL = `${URLS.templateList}?scope=${scope}&q=${term}`;
		templateList = yield this.fetch.request(templateListURL, { method: 'GET' })

		if (templateList.projects.length) {
			templateList.projects.forEach((project) => {
				project.id = project.id.toString()
				project = camelize(project);
			});
		}
		return templateList.projects;
	}).restartable()) templateSearch;


	@(task(function* (term) {
		yield timeout(DEBOUNCE_MS);
		let userScope = this.modelSchema.isSoftware ? 'non_business_project_managers' : 'project_managers'
		let urlParams = `${URLS.suggestReporter}?scope=${userScope}&q=${term}`

		let response = yield this.fetch.request(urlParams, { method: 'GET' });

		let ownerListObject = []
		if (response.users.length) {
			response.users.forEach(user => user.id = user.id.toString());
			ownerListObject = response.users.filter( user => user.email !== this.currentUser.userEmail );
			if (isEmpty(term)) {
				ownerListObject.push(this.currentUserObject);
			}
		}

		return ownerListObject;
	}).restartable()) projectOwnerSearch;

	@(task(function* () {
		let modelSchema = this.modelSchema;
		modelSchema.ownerEmail = modelSchema.projectManager?.email
		let { validations } = yield modelSchema.validate();

		if (modelSchema.hasDirtyAttributes && validations.isValid) {
			let emails = [];

			if (typeof modelSchema.members !== undefined && modelSchema.members?.length) {
				emails = modelSchema.members.map((user) => {
					return { email: user.email };
				});
			}

			let payload = {
				'project': {
					description: modelSchema.description,
					end_date: modelSchema.endDate ? TimeUtil.getDateOnly(modelSchema.endDate, this.moment): null,
					name: modelSchema.name,
					owner_email: modelSchema.ownerEmail,
					project_category: modelSchema.projectCategory,
					public_workspace: modelSchema.publicWorkspace,
					start_date: modelSchema.startDate ? TimeUtil.getDateOnly(modelSchema.startDate, this.moment): null,
					user_emails: emails
				}
			}

			if (this.args.newPage) {
				payload.no_association = true;
			} else {
				payload.meta = { subject: modelSchema.name };
				payload.remote_resource_id = this.args.parentModel.id.toString();
				payload.remote_resource_type = this.resourceType
			}

			if (this.selectedTemplate && this.isCustomTemplate) {
				payload['project']['template_project_id'] = this.selectedTemplate.id;
			} else if(this.selectedTemplate && !this.isCustomTemplate) {
				payload['project']['template_name'] = this.selectedTemplate.id;
			}

			if (this.slackCollabEnabled && this.showSlackField) {
				let slackCollaboration;
				if (this.newChannel) {
					slackCollaboration = {
						realm: "slack",
						realm_channel_name: this.channelName,
						type: "PRIVATE"
					}
				} else {
					slackCollaboration = {
						realm: "slack",
						realm_channel_id: this.channelId
					}
				}

				payload.project = {...payload.project, 'collaboration_group': slackCollaboration }
			}

			this.disableSaveButton = true
			yield this.fetch.request(URLS.createProject, {
				method: 'POST',
				body: payload
			}).then((newEntity) => {
				this.handleProjectSubmit(newEntity);
			}).catch((error) => {
				if (error.error?.length && error.error[0].error_code != 500) {
					this.flashMessages.danger(error.error[0].message);
				} else {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				}
			});
		}
	}).drop()) formSubmit;

	@action
	update(model, property, value, fieldConfig) {
		if (property === 'templateProjectId') {
			if (fieldConfig && fieldConfig.options?.length && value) {
				fieldConfig.options.forEach((option) => {
					if (option.id === value) {
						this.selectedTemplate =	option;
						this.templateFieldUpdate(model, option);
					}
				});
			} else {
				this.selectedTemplate = null;
				this.isCustomTemplate = false;
			}
		}

		if ((property === 'ownerEmail' || property === 'userEmails') && value && this.searchEnabled) {
			let selectedValue;
			let userPropertyName = hashVariableNames[property];
			let targetArray = this.fetchFormOptions.lastSuccessful.value[userPropertyName];

			if (property === 'userEmails') {
				let lastValue = value.slice(-1)[0];
				selectedValue = this.recentSearchResult.find(obj => obj.email === lastValue);
				if (!targetArray.getEach('email').includes(lastValue)) {
					targetArray.pushObject(selectedValue);
				}
			} else {
				selectedValue = this.recentSearchResult.find(obj => obj.email === value);
				if (!targetArray?.getEach('email').includes(value)) {
					targetArray.pushObject(selectedValue);
				}
			}
		}

		set(model, property, value);

		if (property === 'name' && this.slackCollabEnabled && this.newChannel) {
			this.channelName = dasherize(this.modelSchema.name);
		}

		this.searchEnabled = false;
		this.recentSearchResult = null;
	}

	templateFieldUpdate(model, data) {
		this.isCustomTemplate = true;
		this.setNewCategory(model, data.project_category.toString());
	}

	@action
	setNewCategory(model, value) {
		this.selectedCategory = value;
		set(model, 'projectCategory', value);
		if (model.get('isSoftware')) {
			if (this.modelSchema.members?.length) {
				let updatedMembers = this.modelSchema.members.filter(function(member) {
					return !member.business;
				});
				this.modelSchema.set('members', updatedMembers);
			}
			if (this.modelSchema.projectManager?.business) {
				this.modelSchema.set('projectManager', null);
			}
		}
	}

	@action
	setPublicWorkspace(value, dropdown) {
		this.selectedPublicWorkspace = value;
		set(this.modelSchema, 'publicWorkspace', value);

		dropdown && dropdown.actions.close();
	}

	@action
	cancelForm() {
		if (this.args.newPage) {
			this.didInitWithTemplate ? window.history.back() : this.router.transitionTo('projects.index');
		} else {
			this.args?.cancelCallback?.(this.modelSchema);
		}
	}

	@action
	setCurrentTemplateType(type) {
		this.currentTemplateType = type;
		if (type === 'template-project') {
			this.isTemplateSliderOpen = true;
		} else {
			this.selectedTemplate = null;
		}
	}

	@action
	useTemplate(template, isCustomTemplate) {
		this.selectedTemplate = template;
		this.isTemplateSliderOpen = false;
		this.setNewCategory(this.modelSchema, template.project_category.toString());
		this.isCustomTemplate = isCustomTemplate;
	}

	@action
	changeTemplate() {
		this.onChangeTemplate = true;
		this.isTemplateSliderOpen = true;
	}

	@action
	closeSlider() {
		if (!this.onChangeTemplate) {
			this.currentTemplateType = BLANK_PROJECT;
			this.selectedTemplate = null;
			this.isCustomTemplate = false;
		} else {
			this.onChangeTemplate = false;
		}
	}
}
