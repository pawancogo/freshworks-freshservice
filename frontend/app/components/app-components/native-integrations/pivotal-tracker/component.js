import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { A as emberArray } from '@ember/array';
import { APP_OPTIONS, URL_END_POINTS} from 'freshservice/constants/mkp-integrations/pivotal-tracker';
import { PIVOTAL_TRACKER, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/common';
import { scrollToAccordionContainer } from 'freshservice/utils/common';

const APP_NAME = 'pivotal_tracker';
const MODULE_ID = 1;	// Module Id for tickets - 1, PCR can be added later.

export default class PivotalTracker extends Component {
	@service fetch;
	@service('native-integration') integrationProxy;
	@service flashMessages;
	@service store;
	@service intl;
	@tracked appConfigs = null;
	@tracked createPtStoryModal = false;
	@tracked ptStoryObjects = emberArray([]); // To-Do: to be modified
	@tracked isOpen = false;
	@tracked element = null;
	maxViewMoreHeight = 272;
	scrollToContainer = scrollToAccordionContainer;

	constructor() {
		super(...arguments);
		this.getPtData();
	}

	get model() {
		return this.args.model;
	}

	get moduleLocation(){
		return this.args.moduleLocation;
	}

	get pivotalTrackerWidgetId() {
		return WIDGET_ID_BY_NAME[PIVOTAL_TRACKER];
	}

	// Integrated Resources
	@action
	async getPtData(){
		let resources = await this.integrationProxy.getIntegratedResourcesData(APP_NAME, MODULE_ID, this.model.id);
		this.appConfigs = resources.widget_data?.app_info;
		let integratedResources = resources.widget_data?.app_info?.integrated_resources;
		if(integratedResources != undefined){
			await this.processIntegratedResources(integratedResources);
		}
	}

	async processIntegratedResources(integratedResources){
		for(let i = 0; i< integratedResources.length; i++){
			await this.addToStoryObjects(integratedResources[i].remote_integratable_id);
		}
	}
	// Integrated Resources - Ends



	// PT API Calls - Begins
	async addToStoryObjects(storyUrl){
		let fetchStory =  Object.assign({}, URL_END_POINTS.fetchStory);
		fetchStory.rest_url =  this.intl.formatMessage(fetchStory.rest_url, {storyUrl: storyUrl});

		let storyResponse = await this.makeProxyRequest(fetchStory);
		if(storyResponse == undefined || storyResponse.text == undefined || storyResponse.text.length <= 0){
			return;
		}
		this.ptStoryObjects.pushObject(JSON.parse(storyResponse.text));
	}
	// PT API Calls - Ends



	// Sidebar Activation - Begins
	@action
	toggleSidebar() {
		this.createPtStoryModal = !this.createPtStoryModal;
	}

	@action
	viewMoreStories(){
		this.isOpen = !this.isOpen;
	}
	// Sidebar Activation - Ends

	// Helper Methods
	@action
	async makeProxyRequest(payload){
		try {
			let response = await this.integrationProxy.proxyRequest(APP_OPTIONS, payload);
			return response;
		} catch(err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

}