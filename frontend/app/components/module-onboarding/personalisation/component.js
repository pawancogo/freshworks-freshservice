import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { set, action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { PERSONALISATION_URLS, IMAGES, SVG_MAP, ONBOARDING_EMAIL_CONFIG_SETUP_TOPIC, RENAME_MAP } from 'freshservice/constants/admin/onboarding-personalisation';
import { openUrlInPjax } from 'freshservice/utils/common';
import { openUrl } from 'freshservice/utils/common';
import { PRIMARY_WORKSPACE_DISPLAY_ID, GLOBAL_WORKSPACE_DISPLAY_ID, TEMPLATE_TYPES } from 'freshservice/constants/workspace/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import window from 'ember-window-mock';
import { navigateToReactRoute } from 'freshservice/utils/routes';

export default class ModuleOnboardingPersonalisationComponent extends Component {
	@service intl;
	@service fetch;
	@service router;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;
	@service personalizedOnboarding;
	@service workspaces;

	onboardingImages = IMAGES;
	personalisation_urls = PERSONALISATION_URLS;
	primaryWorkspaceId = PRIMARY_WORKSPACE_DISPLAY_ID;
	globalWorkspaceId = GLOBAL_WORKSPACE_DISPLAY_ID;
	svgMap = SVG_MAP;
	@tracked data = {
		onboarding: {},
		recommended_features: {},
		more_recommendations: {}
	};
	@tracked featuresCompleted;
	@tracked activeFeature = false;
	@tracked showExplorePortalModal = false;
	emailConfigTopic = ONBOARDING_EMAIL_CONFIG_SETUP_TOPIC;
	@extendForMSP(EXTENSION_TYPE.PARENT) showMorePersonalisation = true;

	constructor() {
		super(...arguments);
		if (this.personalizedOnboarding.isPersonalizedOnboardingEnabled) {
			this.fetchDataTask.perform();
			this.featuresCompleted = this.getCompletedFeatures();
			this.dyanamicUrlChange();
		}else{
			this.router.transitionTo('dashboard');
		}
	}

	getCompletedFeatures() {
		let completedfeatures = [];
		for (const feature in this.data.recommended_features) {
			if (Object.values(this.data.recommended_features[feature]).every(value => value)) {
				completedfeatures.push(feature);
			} else if(!this.activeFeature){
				this.activeFeature = feature;
			}
		}
		return completedfeatures;
	}

	dyanamicUrlChange(){
		if (this.currentAccount.primaryWorkspaceTicketId) {
			// As we show inline manual in ticket details page, we need to reload the page instead of ember transition
			const freddySummaryStep = this.personalisation_urls.ai_incident_management;
			this.personalisation_urls.ai_incident_management = {
				url: `/a/tickets/${this.currentAccount.primaryWorkspaceTicketId}?topic=${freddySummaryStep.topic}`,
				page_type: ''
			};
		}

		if (this.currentAccount.hasChangesData) {
			this.personalisation_urls.associate_change.url = 'changes.show.index';
			this.personalisation_urls.associate_change.param = this.currentAccount.firstChangeId;
		}
	}

	get isPrimaryWSIsHR() {
		if(this.currentAccount.msp) return false;
		let apiName = this.workspaces.getWorkspacePropertyById(this.primaryWorkspaceId, 'apiName');
		return apiName === TEMPLATE_TYPES.hr;
	}

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	visitFeature(step){
		let feature = this.personalisation_urls[step];

		if (feature) {
			if (step === 'create_workspace'  ||(!this.currentAccount.isMultiWorkspaceMode && ['raise_sr', 'setup_email_channel'].includes(step))) {
				// saving a localstorage to open workspace switcher left panel when going from here.
				localStorage.setItem('onboarding-create-workspace', true);
				let url = `/ws/${this.workspaceId}/admin/home`;
				// topic to trigger inline manual in admin home
				const topic = feature.topic;
				if(topic) {
					url += `?topic=${topic}`;
				}
				openUrl(url);
			} else {
				switch (feature.page_type) {
					case 'ember':
						if (feature.param) {
							this.router.transitionTo(feature.url, feature.param );
						} else {
							this.router.transitionTo(feature.url);
						}
						break;
					case 'react':
						navigateToReactRoute(feature.url);
						break;
					case 'ws_hardrefresh':
						window.open(`/ws/${this.primaryWorkspaceId}${feature.url}`, '_self');
						break;
					case 'legacy':
						openUrlInPjax(feature.url);
						break;
					case 'external':
						window.open(feature.url, '_blank');
						break;
					default:
						window.open(feature.url, '_self');
						break;
				}
			}
		}
	}

	get basicStepsCompleted() {
		return Object.values(this.data.onboarding).filter(Boolean).length;
	}
	get workspaceId() {
		return this.currentAccount.currentWorkspaceId;
	}

	get basicAllSteps() {
		return Object.values(this.data.onboarding).length;
	}

	// Return global vs primary workspace ID based on account mode.
	get workspaceIdBasedOnAccountMode(){
		if(this.currentAccount.msp){
			return this.globalWorkspaceId;
		}
		return this.primaryWorkspaceId;
	}

	get featureDisplayNameConfig(){
		let config = {};
		for (const feature in this.data.recommended_features) {
			if (this.isPrimaryWSIsHR && RENAME_MAP['hr'][feature]) {
				let renamedFeature = RENAME_MAP['hr'][feature];
				config[feature] = this.intl.t(`onboarding_personalisation.${renamedFeature}`);
			} else {
				config[feature] = this.intl.t(`onboarding_personalisation.${feature}`);
			}
		}
		return config;
	}

	@(task(function* () {
		try {
			let response = yield this.fetch.request('getting-started/account/meta', {
				method: 'GET',
			});
			let data = yield response;
			set(this, 'data', data);
			this.featuresCompleted = this.getCompletedFeatures();
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop())
	fetchDataTask;

	@action
	toggleModal() {
		this.showExplorePortalModal = !this.showExplorePortalModal;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	@action
	complete_recommendation(step) {
		let param = {
			more_recommendations: {
				[step]: true
			}
		};
		this.personalizedOnboarding.saveOnboardingProgress(param).then((res) => {
			if (res) {
				this.visitFeature(step);
			}
		});
	}
	@action
	featuresCompletion(step , feature) {
		let stepsCompletedOnClick = ['create_project' , 'update_project', 'create_schedule', 'connect_monitoring_tool', 'create_journey', 'initiate_journey' ];
		if (stepsCompletedOnClick.includes(step)) {
			// step completion for particular steps in features
			let param = {
				recommended_features: {
					[feature]: {
						[step]: true
					}
				}
			};
			this.personalizedOnboarding.saveOnboardingProgress(param).then((res) => {
				if (res) {
					this.visitFeature(step);
				}
			});
		}
		else{
			this.visitFeature(step);
		}
	}
}
