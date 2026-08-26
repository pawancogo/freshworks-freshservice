import Component from '@glimmer/component';
import { set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from "ember-concurrency";
import { APP_OPTIONS, URL_END_POINTS, PT_FORM_SCHEMA, WEBHOOK_VALUE} from 'freshservice/constants/mkp-integrations/pivotal-tracker';
import translatePaths from 'freshservice/utils/translate-path-value';

export default class PtNewStory extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service currentAccount;
	@service flashMessages;
	@service v1Api;
	@tracked formSchema = PT_FORM_SCHEMA;
	options = APP_OPTIONS;
	constructor() {
		super(...arguments);
		this.processFormRendering.perform();
		this.ptModel = this.store.createRecord('integrations/pivotal-tracker',{
			name: this.model.subject,
			description: this.ptDescription
		});
	}

	get model() {
		return this.args.model;
	}

	get ptDescription(){
		return `${this.intl.t('fs.integrations.pivotal_tracker.pivotal_ticket_id')}${this.model.id}\n\n${this.intl.t('fs.integrations.pivotal_tracker.requester_email')}${this.model.requester.email}\n\n${this.intl.t('fs.integrations.pivotal_tracker.description_text')}${this.model.descriptionText}`
	}

	@task(function *(){
		this.formSchema = translatePaths(PT_FORM_SCHEMA, this.intl);
		let getProjectData = yield this.getProjectData.perform();
		set (this.formSchema.fields.filter((field) => {return field.name === "project"})[0], 'getChoices', getProjectData);
	}) processFormRendering;


	// On Save Action - Begins
	@(task(function* () {
		let { validations } = yield this.ptModel.validate();
		if (!validations.isValid){
			return false;
		}
		let isPTStoryCreated = yield this.transformAndCreate();
		if (isPTStoryCreated) {
			this.args.toggleSidebar();
		}
	}).drop()) submitPtStory;

	async transformAndCreate(){
		let bodyJson = {
			name: this.ptModel.name,
			story_type: this.ptModel.storyType,
			description: this.ptModel.description,
		};
		let createStory =  Object.assign({}, URL_END_POINTS.createStory);
		createStory = {...createStory, 
			rest_url: this.intl.formatMessage(createStory.rest_url, {projectId: this.ptModel.project.id}),
			body: JSON.stringify(bodyJson),
			dataType: "json"
		}
		try {
			let proxyResponse = await this.args.makeProxyRequest(createStory);
			if(proxyResponse.text == undefined){
				return false;
			}
			this.flashMessages.success(this.intl.t('fs.integrations.pivotal_tracker.story_added_successfully'));
			let jsonResponse = JSON.parse(proxyResponse.text);
			this.args.ptStoryObjects.pushObject(jsonResponse);
			await this.updateConfig(jsonResponse);
			return true;
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	async updateConfig(createResponse){
		// Sort Webhooks
		this.getAllWebhooks();

		// Update local configs
		let updateConfigUrl =  Object.assign({}, URL_END_POINTS.updateConfig);
		updateConfigUrl.rest_url = this.intl.formatMessage(updateConfigUrl.rest_url,
			{
				domain: this.v1Api.domain,
				project_id: this.ptModel.project.id,
				story_id: createResponse.id,
				application_id: this.args.appConfigs.application.id,
				ticketId: this.model.id,
				name: createResponse.name,
				url: createResponse.url,
				project_name: this.ptModel.project.name,
				story_type:createResponse.story_type
			});

			let options = {
				method: URL_END_POINTS.updateConfig.method,
			}

			await this.fetch.request(updateConfigUrl.rest_url, options, true);
	}

	async getAllWebhooks(){
		let getWebhooks =  Object.assign({}, URL_END_POINTS.getWebhooks);
		getWebhooks.rest_url = this.intl.formatMessage(getWebhooks.rest_url, {projectId: this.ptModel.project.id});
		let proxyResponse = await this.args.makeProxyRequest(getWebhooks);
		if(proxyResponse.text == undefined){
			return;
		}
		this.processAndUpdateConfigs(JSON.parse(proxyResponse.text));

	}

	async processAndUpdateConfigs(webhooks){
		if(webhooks == undefined){
			return;
		}
		let isWebhookPresent = false;
		for(let i =0; i<webhooks.length; i++){
			if(webhooks[i]['webhook_url'].includes(this.currentAccount.full_domain + WEBHOOK_VALUE)){
				isWebhookPresent = true;
				break;
			}
		}
		if(isWebhookPresent) return;

		//Logic to update backend configs
		let appConfigs = this.args.appConfigs.configs;
		if(appConfigs['webhooks_applicationid'].includes(this.ptModel.project.id) || appConfigs['pivotal_update'] != 1){
			return;
		}
		let bodyJson = {
			"project_id": this.ptModel.project.id,
			"webhook_url": this.currentAccount.full_domain + WEBHOOK_VALUE
		};
		let setWebhooks =  Object.assign({}, URL_END_POINTS.setWebhooks);
		setWebhooks.rest_url = this.intl.formatMessage(setWebhooks.rest_url, {projectId: this.ptModel.project.id});
		setWebhooks["body"] = JSON.stringify(bodyJson);
		await this.args.makeProxyRequest(setWebhooks);
	}
	// On Save Action - Ends

	// PT API calls - Begins
	@task(function *(){
		let projectResponse = yield this.args.makeProxyRequest(URL_END_POINTS.fetchProjects);
		if(projectResponse == undefined || projectResponse.text == undefined || projectResponse.text.length <= 0){
			return;
		}
		return JSON.parse(projectResponse.text);
	}) getProjectData;
	// PT API calls - Ends
}