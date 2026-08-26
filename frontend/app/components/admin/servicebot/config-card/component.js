import EmberObject, { action } from '@ember/object';
import { inject as service } from '@ember/service';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { getFeatureConfig } from 'freshservice/utils/modules/servicebot/get-config-details';

export default class AdminMsteamsConfigCardComponent extends Component {
	@service intl;
	@service currentAccount;
	@service fetch;
	@service flashMessages;

	@tracked feature;

	hasLegacyVAMigrated = this.currentAccount.hasTempFeature(
		'mee_legacy_va_migrate'
	);

	/** Inputs */
	isInstallPage = this.args.isInstallPage || false; // Deprecated after features modal removed from install page. Always false for new users

	constructor() {
		super(...arguments);

		this.feature = EmberObject.create(
			this.args.isInstallPage
				? this.args.feature
				: getFeatureConfig({
						apiData: this.args.model,
						appType: this.args.appType,
						plan: this.currentAccount.subscription.subscription_plan,
						configData: this.args.featureConfig,
						workspaceId: this.args.workspaceId,
						currentAccount: this.currentAccount
				  })
		);
	}

	get isFeatureDisabled() {
		return this.feature.disabled;
	}

	get showAiAgentStudioDeployedMessage() {
		return Boolean(this.feature.showAiAgentStudioDeployedMessage);
	}

	get showDisabledToggleTooltip() {
		return this.isFeatureDisabled && !this.showAiAgentStudioDeployedMessage;
	}

	get aiAgentStudioDeployedMessageKey() {
		const messageKeys = {
			slack: 'fs.slack.toggle_ai_agent_studio_deployed_note',
			gchat: 'fs.gchat.toggle_ai_agent_studio_deployed_note',
			msteams: 'fs.msteams.toggle_ai_agent_studio_deployed_note'
		};

		return messageKeys[this.args.appType];
	}

	get shouldShowSubConfigs() {
		return (
			this.feature.state &&
			this.args.isSettingsPage &&
			Boolean(this.feature.subConfigs)
		);
	}

	get shouldShowSubmodule() {
		if (this.showAiAgentStudioDeployedMessage) {
			return false;
		}

		return (this.feature.name === 'virtual_agent') ?
		(this.shouldShowSubConfigs && !this.args.hideOldManageChannel) :
		this.shouldShowSubConfigs;
	}

	get showShowTestModeSubModule() {
		if (this.showAiAgentStudioDeployedMessage) {
			return false;
		}

		// Controlled rollout must not depend on subConfigs. Some apps (e.g. GChat) have no VA submodules,
		// but still use testing_mode + TestmodeCard when VA is enabled.
		return (
			this.feature.name === 'virtual_agent' &&
			this.feature.state &&
			this.args.isSettingsPage &&
			this.args.hideOldManageChannel
		);
	}

	onUpdateFail(name) {
		this.updateToggleState(name, !this.toggleState);
		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
	}

	updateToggleState(name, state) {
		// Update state of the feature or subConfig feature
		if (name === this.feature.name) {
			this.feature = {
				...this.feature,
				state
			};
		} else {
			const subConfig = this.feature.subConfigs?.find?.((sc) => sc.name === name);
			if (subConfig) {
				subConfig.state = state;
			}
		}

		if(name === 'virtual_agent' && !state && this.hasLegacyVAMigrated) {
			this.args.onVAToggleChange?.(state);
		}

		this.args.updateFeatureState?.(this.args.workspaceId, name, state);
	}

	@(task(function* (name, state) {
		let obj =
			name === this.feature.name
				? this.feature.apiMapping
				: this.feature.subConfigs.find((subConfig) => subConfig.name === name)
						?.apiMapping;
		const requestOptions = {
			method: 'PUT',
			body: {
				[obj.parentObj]: {
					[obj.payloadKey]: state
				}
			}
		};

		if (this.args.workspaceId) {
			requestOptions.body.workspace_id = this.args.workspaceId;
		}

		yield this.fetch
			.request(obj.api, requestOptions)
			.then(() => this.updateToggleState(name, state))
			.catch(() => this.onUpdateFail(name));
	}).restartable())
	updateConfig;

	@action
	onToggle(name, value) {
		this.toggleState = value;
		if (this.args.isSettingsPage) {
			this.updateConfig.perform(name, value);
		} else {
			this.feature.onToggle(name, value);
		}
	}
}
