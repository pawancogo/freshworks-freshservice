import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { CONFIG_API_PATH } from 'freshservice/constants/admin/freddy-configs';
import FreddyConfigState from 'freshservice/Class/freddy/config-state';
import { TFS_V2_FLAG } from 'freshservice/constants/admin/tfs-constants';
import { shouldShowStsProcessingBadge } from 'freshservice/utils/freddy-configs/sts-consent-checks';

const SIMILAR_INCIDENT_SUGGESTER_CONFIG_NAME = 'similar_incident_suggester';

export default class FreddyConfigsStateComponent extends FreddyConfigState {
	@service currentAccount;
	@service flashMessages;
	@service fetch;
	@service intl;
	@service('freddy-configs-data') freddyConfigsData;

	@tracked showStsDisablePopup = false;

	constructor(owner, args) {
		super(owner, args);
		this._onRolloutToggle = this.onRolloutToggle.bind(this);
		window.addEventListener('freddyConfigRolloutToggle', this._onRolloutToggle);
	}

	willDestroy() {
		super.willDestroy?.();
		window.removeEventListener('freddyConfigRolloutToggle', this._onRolloutToggle);
	}

	get configOptions(){
		return this.args.configOptions;
	}

	get renderHint(){
		if (this.isSupportPortalAiAgentConflict || this.isConversationalSupportAiAgentConflict) {
			return false;
		}

		const showHintWhenEnabled = this.configOptions?.showHintWhenEnabled;
		const showHintWhenToggleOffState = this.configOptions?.showHintWhenToggleOffState;
		const showHintOnToggleOff = this.configOptions?.showHintOnToggleOff;

		return this.configOptions && this.configOptions.hintMessage && (this.isDeactivated || (showHintWhenEnabled && showHintWhenToggleOffState && !this.toggleState) || (showHintOnToggleOff && !this.toggleState));
	}

	dispatchRolloutToggle(state) {
		window.dispatchEvent(
			new CustomEvent('freddyConfigRolloutToggle', {
				detail: { configName: this.configName, state }
			})
		);
	}

	onUpdateFail(error){
		console.error(error); // eslint-disable-line no-console
		this.toggleState = !this.toggleState; //Toggling it back to old state as the update failed
		this.dispatchRolloutToggle(this.toggleState);
		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
	}

	onUpdateSuccess(state){
		const configFeatureMapping = this.configFeatureMapping;

		if(configFeatureMapping.accountAttrName){
			//*Updating ACCOUNT_ATTRIBUTES below as the config change will get updated from backend only on full page reload
			this.currentAccount.overrideAccountAttribute(configFeatureMapping.accountAttrName, state);
		}
		if (this.configName === SIMILAR_INCIDENT_SUGGESTER_CONFIG_NAME && this.currentAccount.hasTempFeature('ai_copilot_sts_geo_slider') && state ) {
			this.flashMessages.success(this.intl.t('freddy_configs.similar_ticket_suggester_banner.enable_sts'));
		}
		if (state && this.configName === 'freddy_insights'){
			this.flashMessages.success(this.intl.t('fs.alert_intelligence.freddy_status.enable_freddy_insights'));
		}
		if (state && this.configName === 'kbase_insights'){
			this.flashMessages.success(this.intl.t('freddy_configs.kbase_topic_recomendationInfo'));
		}
		if (this.configName === 'ticket_field_suggester' && this.currentAccount.hasTempFeature(TFS_V2_FLAG)) {
			this.onTfsToggle(state);
		}
		if (this.args.updateModalConfig) {
			this.args.updateModalConfig(state);
		}
	}

	@(task (function*(state){
		const requestOptions = {
			method: 'PUT',
			body:{
				[this.configName]: state
			}
		}

		yield this.fetch.request(CONFIG_API_PATH, requestOptions)
					.then(()=>this.onUpdateSuccess(state))
					.catch((error)=>this.onUpdateFail(error));

	}).restartable()) updateConfig;

	@action
	onToggle(value){
		const shouldShowStsPopup = shouldShowStsProcessingBadge(this.currentAccount, this.freddyConfigsData.apiData);
		if (this.configName === SIMILAR_INCIDENT_SUGGESTER_CONFIG_NAME && value === false && shouldShowStsPopup) {
			this.showStsDisablePopup = true;
			this.toggleState = true;
			return;
		}
		this.toggleState = value;
		this.dispatchRolloutToggle(value);
		this.updateConfig.perform(value);
	}

	onRolloutToggle(event) {
		const detail = event?.detail || {};
		if (detail.configName === this.configName) {
			this.toggleState = Boolean(detail.state);
		}
	}

	onTfsToggle(state) {
		const event = new CustomEvent('tfsToggleEvent', {
			detail: { state }, // Pass the state as part of the event's detail object
		});
		document.dispatchEvent(event);
	}
}
