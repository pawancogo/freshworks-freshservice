import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { openUrl, nativeFormSubmit } from 'freshservice/utils/common';
import { APP_TYPE as SLACK_APP_TYPE, SLACK_FEATURES_RENDER_ORDER, SLACK_APP_SCREENSHOTS, ESM_SLACK_APP_SCREENSHOTS } from 'freshservice/constants/admin/servicebot/slack';
import { APP_TYPE as MS_TEAMS_APP_TYPE, TEAMS_FEATURES_RENDER_ORDER, APP_SCREENSHOTS as MS_TEAMS_APP_SCREENSHOTS, ESM_MS_TEAMS_APP_SCREENSHOTS } from 'freshservice/constants/admin/servicebot/msteams';
import { APP_TYPE as GCHAT_APP_TYPE, GCHAT_FEATURES_RENDER_ORDER, GCHAT_APP_SCREENSHOTS, ESM_GCHAT_APP_SCREENSHOTS } from 'freshservice/constants/admin/servicebot/gchat';
import { SERVICEBOT_APP_CONSTANTS } from  'freshservice/constants/admin/servicebot/app_constants';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
export default class ServicebotInstallPageComponent extends Component {
	@service intl;
	@service currentAccount

	@tracked featuresData = {};
	authUrl;
	modulePrefix;
	planCumulativeFeatureMapping;
	featuresInitialStateMap;
	featureRenderOrder;

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get appFeaturesRenderOrder() {
		return {
			[SLACK_APP_TYPE]: SLACK_FEATURES_RENDER_ORDER,
			[MS_TEAMS_APP_TYPE]: TEAMS_FEATURES_RENDER_ORDER,
			[GCHAT_APP_TYPE]: GCHAT_FEATURES_RENDER_ORDER
		};
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get appScreenshots() {
		let isEsmCloudType = this.currentAccount.isEsmCloudType;
		return {
			[SLACK_APP_TYPE]: isEsmCloudType ? ESM_SLACK_APP_SCREENSHOTS : SLACK_APP_SCREENSHOTS,
			[MS_TEAMS_APP_TYPE]: isEsmCloudType ? ESM_MS_TEAMS_APP_SCREENSHOTS : MS_TEAMS_APP_SCREENSHOTS,
			// TODO: Replace placeholders with real screenshots when available
			[GCHAT_APP_TYPE]: isEsmCloudType ? ESM_GCHAT_APP_SCREENSHOTS : GCHAT_APP_SCREENSHOTS
		};
	}

	get subscribedPlan(){
		return this.currentAccount.subscription.subscription_plan;
	}

	get classNames(){
		return `servicebot-app ${this.args.classNames ? this.args.classNames : ''}`;
	}

	get breadcrumbs() {
		return [{
			title: this.args.title,
			testId: 'servicebot-install-page-title'
		}]
	}

	constructor(){
		super(...arguments);
		/**
		 * As the layout and most of the ui are similar for apps like slack or msteams we are using @appConstants argument to generalize it.
		 * On building for slack or any similar app, set the below variables based on the @appConstants argument.
		 * The @appConstants is constructed in the route model which basically contains the respective app's constants.
		 */
		this.appConstants = SERVICEBOT_APP_CONSTANTS[this.args.appName](
			this.intl,
			this.currentAccount.subscription.subscription_plan,
			this.currentAccount.hasTempFeature('mee_legacy_va_migrate'),
			this.currentAccount,
			{
				appFeaturesRenderOrder: this.appFeaturesRenderOrder,
				appScreenshots: this.appScreenshots
			}
		);
		this.authUrl = this.appConstants.authUrl;
		this.planCumulativeFeatureMapping = this.appConstants.planCumulativeFeatureMapping;
		this.featuresInitialStateMap = this.appConstants.featuresInitialStateMap;
		this.modulePrefix = this.appConstants.modulePrefix;
		this.featureRenderOrder = this.appConstants.featureRenderOrder;
		this.app = this.appConstants.appDetails;
		this.app.isInProgress = Boolean(this.args.model.uninstall_in_progress);
		this.virtualAgentWithEsm = this.args.model.virtual_agent_with_esm;
		this.constructFeaturesData();
	}

	constructFeaturesData(){
		const featuresArr = this.planCumulativeFeatureMapping[this.subscribedPlan];
		featuresArr.forEach(feature=>{
			this.featuresData[feature] = this.featuresInitialStateMap[feature];
		});
	}

	@action
	onInstallHandler(){
		if(this.args.appName === MS_TEAMS_APP_TYPE && !this.currentAccount.hasTempFeature('ms_teams_v2')) {
			const payload = {
				authenticity_token: this.currentAccount.getCsrfToken(),
				id: 'msteams-freshservice'
			}
			const endpoint = '/integrations/marketplace_apps/msteams-freshservice/install'
			nativeFormSubmit(endpoint, 'POST', payload);
		}
		else {
			this.openAuthorizeUrl();
		}
	}

	@action
	openAuthorizeUrl(){
		let url = this.authUrl;
		let featuresArr = [];
		let queryParams = new URLSearchParams();

		//Only features that are in toggled on state should be passed as query param
		this.planCumulativeFeatureMapping[this.subscribedPlan].forEach(feature=>{
			if(this.featuresData[feature]===true){
				featuresArr.push(feature);
			}
		});

		/**
		 * If virtual_agent is left out in Pro plan with THP on, use this flag to add it back in
		 * If the modal is open (not restricted rollout), only add it if featuresData.virtual_agent (modal value check)
		 * If the modal is not opened and we're directly passing (restricted rollout onwards), always push virtual_agent
		 */
		const canForceVAForTHP =  !!this.featuresData.virtual_agent;

		if (
			canForceVAForTHP &&
			this.currentAccount?.virtualAgentEnabled &&
			!featuresArr.includes('virtual_agent')
		) {
			featuresArr.push('virtual_agent');
		}

		featuresArr.length && queryParams.append('features', featuresArr.toString());

		(this.args.appName === 'slack') && queryParams.append('create_channel', true);

		if(queryParams.size){
			url += `?${queryParams.toString()}`;
		}

		openUrl(url);
	}

	@action
	updateFeaturesData(feature, value){
		this.featuresData[feature] = value;
	}
}
