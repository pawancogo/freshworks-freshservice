import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { next } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import ENV from 'freshservice/config/environment';
import { timeZoneMap } from 'freshservice/constants/date-time';
import { hookDynamicBannerBasedCalc, jsonStringify } from 'freshservice/utils/common';
import { MFEController } from 'freshservice/constants/mfe-controller';
import { APP_PROPS, FREDDY_API_NAMESPACE, XAUTH_API_URL } from 'freshservice/constants/freddy-ai';
import { getInsightFilters } from 'freshservice/utils/insight-filters-utils';

export default class ModuleFreddy extends Component {
	@service currentUser;
	@service currentAccount;
	@service fetch;
	@service agentsGroups;
	@service workspaces;
	@service intl;

	@tracked groups = null;

	registryUrl = this.currentAccount.freddyAiKeys.registry_url;
	hasRCAEnabled = this.currentAccount.hasFreddyConfig('freddy_insights_rca_enabled');

	// DEBUG MODE NOTE: url Params to enable debug mode options
	isDebugMode = window.location.search.includes('debug=true');

	get canLoadMFEApp() {
		return !this.getXAuthToken.isRunning;
	}

	get isInsightsVisible() {
		const exception_privilege = this.currentAccount.skipFreddyAddonCheck && this.currentUser.hasAbility("freddy_insights");
		const addon_privilege = (this.currentAccount.hasFreddyInsightFeatureEnabled || this.currentUser.hasAbility('manage_account')) && this.currentUser.hasAbility("ai_freddy_insights");
		return Boolean(exception_privilege || addon_privilege);
	}

	// Documentation for APP Props: https://confluence.freshworks.com/display/SHAR/AppProps
	get appProps() {
		let _appProps = {
			...APP_PROPS,
			isInsightsVisible: this.isInsightsVisible,
			isInsightsFilterVisible: this.currentAccount.hasFreddyConfig('freddy_insights_rca_enabled'),
			agentIcon: this.currentUser.avatarUrl,
			agentName: this.currentUser.userName,
			agentEmail: this.currentUser.userEmail,
			agentTimezone: timeZoneMap[this.currentUser.timeZone],
			apiNamespace: FREDDY_API_NAMESPACE,
			locale: this.currentUser.language || this.currentAccount.language,
			insightsEnablementTime: this.currentAccount.hasFreddyConfig('insights_enablement_time'),
			insightsWithNewLayout: this.currentAccount.hasFreddyConfig('insights_layouts_enabled'),
			isPromptsVisible: this.currentAccount.hasFreddyConfig('prompts_enabled_account'),
			mode: window.mode === 'classic-ui' ? '' : 'dew',
			isInsightsSettingsEnabled: this.currentUser.isInsightsSettingsEnabled,
			customHeaders: {
				'x-auth-token'        : this.getXAuthToken.lastSuccessful?.value,
				'x-fw-original-domain': this.currentAccount.freddyAiKeys.domain
			}
		}


		if (this.currentAccount.hasFreddyConfig('freddy_insights_popup_enabled')) {
			_appProps.insightsOnboarding = {
				hasInsightsAdminAccess     : this.currentAccount.hasFreddyConfig('insights_admin_access'),
				isInsightsActivated        : this.currentAccount.hasFreddyInsightsEnabled,
				/**Used by the MFE to trigger activation flow.
				When this function invoked, it runs the activateInsights task in this component.**/
				insightsActivationCallback : () => {
					/* istanbul ignore next */
					return this.activateInsights.perform();
				}
			};
		}

		if(this.currentAccount.hasFreddyInsightsEnabled) {
			_appProps.accountInfo = {
				status: this.currentAccount.subscription?.state,
				product: 'freshservice',
				region: this.currentAccount.shardRegion
			}
		}

		// DEBUG MODE NOTE: For debugging by any developers
		if(this.isDebugMode) {
			const customHeaders = { customHeaders: {..._appProps.customHeaders, ...(localStorage.getItem('mfe-app-props') && JSON.parse(localStorage.getItem('mfe-app-props'))) }};
			_appProps = { ..._appProps,  ...customHeaders };
		}

		return _appProps;
	}

	get appPropsForTest() {
		return ENV.environment === 'test' && this.appProps ? JSON.stringify(this.appProps) : null;
	}

	publishInsightFilters() {
		const MFEInstance = MFEController.namespace('mfe1');
		MFEInstance.subscribe('from_child_react', () => {
			const params = { workspaces: this.workspaces.allWorkspaces, groups: this.groups };
			MFEInstance.publish({
				eventName: 'from_app_shell',
				action: {
					type: 'SET_INSIGHTS_FILTER',
					sender: 'reactMFE1',
				},
				payload: jsonStringify(getInsightFilters(params, this.intl.t.bind(this.intl))),
				targetOrigin: '*',
			});
		});
	}

	constructor() {
		super(...arguments);
		this.hasRCAEnabled && this.setupInsightFilters.perform();

		this.getXAuthToken.perform();

		// DEBUG MODE NOTE: For debugging AI First App. For temporarily mapping the FS's own Ask Freddy MFE Instance
		if (this.isDebugMode) {
			this.registryUrl = localStorage.getItem('mfe-registry-url') ?? this.registryUrl;
		}

		next(() => {
			const mfeWrapper = document.querySelector('.mfe-wrapper');
			hookDynamicBannerBasedCalc([{ el: mfeWrapper, setElmCustomProperty: 'height', heightCalcUnit: 'vh' }]);
		});
	}

	@(task(function* () {
		if(!this.isInsightsVisible) {
			return;
		}
		/* eslint-disable no-console */
		const response = yield this.fetch.request(XAUTH_API_URL).catch((err) => console.error(err));
		return response?.token;
	}).drop()) getXAuthToken;

	@(task(function* () {
		if (this.agentsGroups.isRunning) {
			yield this.agentsGroups.taskInstance;
		}
		this.groups = this.agentsGroups.groups.toArray();
		this.publishInsightFilters();
	}).drop())
	setupInsightFilters;

	// Invoked by appProps.insightsActivationCallback from the MFE to enable Insights.
	@(task(function* () {
		/* istanbul ignore next */
		yield this.fetch.request('freddy-configs', {
			method: 'PUT',
			body: {
				freddy_insights: true
			}
		});
	}).drop()) activateInsights;
}
