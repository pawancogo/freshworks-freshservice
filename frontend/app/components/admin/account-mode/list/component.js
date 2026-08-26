import Component from '@glimmer/component';
import window from 'ember-window-mock';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { action, computed, set } from '@ember/object';
import ENV from 'freshservice/config/environment';
import { ADMIN_ROUTE } from 'freshservice/constants/rails-route';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { task } from 'ember-concurrency';

const ACCOUNT_MODE_CONFIG = {
	esm: { features: 2, changes: 6, active: (mspMode) => !mspMode },
	msp: { features: 2, changes: 6, active: (mspMode) => mspMode }
};

export default class AccountModeListComponent extends Component {
	@service currentAccount;
	@service fetch;
	@service intl;
	@service flashMessages;

	@tracked toggleSwitchToModeModal = false;
	@tracked isMspMode = this.currentAccount.hasFeature('msp_plugin');
	@tracked selectedMode;
	@tracked issues;

	globalSettingsRoute = `${ENV.workspacePath}${GLOBAL_WORKSPACE_DISPLAY_ID}${ADMIN_ROUTE}`;
	adminHomeUrl = ADMIN_ROUTE;

	get breadcrumbs() {
		return [{
			title: this.intl.t("fs.account_mode.title"),
			testId: 'account-mode-title'
		}]
	}

	@tracked preValidationState = true;

	get tempFlagEnabled() {
		return this.currentAccount.hasTempFeature('esm_multiple_portals_itsm');
	}

	get isMultiPortalFeatureEnabled() {
		return this.currentAccount.hasFeature('multiple_portals_itsm');
	}

	constructor() {
		super(...arguments);
	}

	get multiPortalEnabled() {
		return this.tempFlagEnabled && this.isMultiPortalFeatureEnabled;
	}

	@computed('isMspMode', 'multiPortalEnabled', 'tempFlagEnabled')
	get accountModes() {
		const mspModeSuffix = this.isMspMode ? '_msp' : '';
		let modes = [], localePrefix, features, changes, index;

		Object.keys(ACCOUNT_MODE_CONFIG).forEach(mode => {
			localePrefix = `fs.account_mode.${mode}`;
			features = [];
			changes = [];

			for(index = 1; index <= ACCOUNT_MODE_CONFIG[mode].features; index++) {
				features.push(this.intl.t(`${localePrefix}.features.feature${index}${mspModeSuffix}`));
			}
			if (this.multiPortalEnabled && mode === 'esm') {
				features.push(this.intl.t('fs.account_mode.esm.features.feature3'));
			}
			for(index = 1; index <= ACCOUNT_MODE_CONFIG[mode].changes; index++) {
				changes.push(this.intl.t(`${localePrefix}.switch_to_mode.changes.change${index}`));
			}

			modes.push({
				img: mode == 'esm'? '/a/assets/images/module-workspaces/org-service.svg' : '/a/assets/images/module-workspaces/client-service.svg',
				title: this.intl.t(`${localePrefix}.title${mspModeSuffix}`),
				features,
				active: ACCOUNT_MODE_CONFIG[mode].active(this.isMspMode),
				switchToMode: {
					title: this.intl.t(`${localePrefix}.switch_to_mode.title${this.tempFlagEnabled ? '_new' : ''}`),
					subTitle: this.intl.t(`${localePrefix}.switch_to_mode.sub_title`),
					description: this.intl.t(`${localePrefix}.switch_to_mode.description`),
					warning: this.intl.t(`${localePrefix}.switch_to_mode.warning`),
					changes,
					confirm: this.tempFlagEnabled ? this.intl.t('fs.account_mode.mode_switch_impacts.switch_now_btn') : this.intl.t(`${localePrefix}.switch_to_mode.confirm`),
				}
			});
		});
		return modes;
	}

	get shouldValidate() {
		// if ESM to MSP flow && flag is enabled && if account has multiportal feature enabled
		return this.multiPortalEnabled && !this.isMspMode;
	}
	get disableSubmit() {
		return this.switchMode.isRunning || (this.issues && this.issues.valid === false)
	}

	get modalTitle() {
		if (this.issues && this.issues.valid === false) {
			return this.intl.t('fs.account_mode.mode_switch_impacts.issues.title');
		}
		return this.selectedMode.switchToMode.title;
	}

	get showBackBtn() {
		return (
			this.tempFlagEnabled &&
			!this.preValidationState &&
			this.issues &&
			this.issues.valid === false
		);
	}

	startOverState() {
		this.preValidationState = true;
		this.issues = undefined;
	}

	@action
	openSwitchToModeModal(mode) {
		this.selectedMode = mode;
		this.toggleSwitchToModeModal = true;
	}

	@action
	closeAction() {
		this.startOverState();
	}

	@action
	backToPrevalidation() {
		this.startOverState();
	}

	@task(function* () {
		// fetch from validate_esm_to_msp_switch
		const response = yield this.fetch.request('/itil/account_settings/mode_switch_details?esm=true',{ method: 'GET' }, true);
		const result = yield response.json();
		return result;
	}).drop() validate;

	@task(function* () {
		try {
			if (this.preValidationState && this.shouldValidate) {
				let issues = yield this.validate.perform();
				this.preValidationState = false
				set(this, 'issues', issues);
				if (!issues.valid) {
					return;
				}
			}
			let key = 'enable', target = 'msp';

			if (this.isMspMode) {
				key = 'disable';
				target = 'esm';
			}
			yield this.fetch.request(
				`/itil/account_settings/${key}_msp_plugin?esm=true`,
				{ method: 'POST' }, true
			);
			if (this.tempFlagEnabled) {
				this.flashMessages.success(this.intl.t(`fs.account_mode.${target}.switch_to_mode.success_msg`));
			}
			this.toggleSwitchToModeModal = false;
			window.location.reload();
		} catch(e) {
			console.log(e)
			this.flashMessages.danger(
				e.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong')
			);
			this.toggleSwitchToModeModal = false;
		}
	}).drop() switchMode;
}
