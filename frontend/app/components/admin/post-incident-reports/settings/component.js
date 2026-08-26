import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { pirConfigRequest } from 'freshservice/utils/post-incident-reports-config';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';

const WS_PATTERN = /ws\/(\d+)/;
export default class AdminPostIncidentReportsSettingsComponent extends Component {
	@service flashMessages;
	@service intl;
	@service currentAccount;
	@service fetch;

	@tracked pirConfig = null;

	constructor() {
		super(...arguments);
		this.loadPirConfig.perform();
	}

	get workspaceId() {
		return (
			this.currentAccount.currentWorkspaceId ||
			workspaceUrlPrefix(true)?.match(WS_PATTERN)?.[1]
		);
	}

	/**
	 * Returns the boolean value of a specific config flag.
	 */
	getConfigValue(configKey, fieldKey) {
		return this.pirConfig?.config?.[configKey]?.[fieldKey] ?? false;
	}

	/**
	 * Builds the updated config payload with new value.
	 */
	buildConfigPayload(configKey, fieldKey, newValue) {
		const { config = {} } = this.pirConfig || {};
		const currentConfig = config[configKey] || {};

		return {
			...this.pirConfig,
			config: {
				...config,
				[configKey]: {
					...currentConfig,
					[fieldKey]: newValue,
				},
			},
		};
	}

	/**
	 * Loads the PIR configuration.
	 */
	@task(function* () {
		try {
			this.pirConfig = yield pirConfigRequest(this.fetch, this.workspaceId);
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()
	loadPirConfig;

	/**
	 * Toggles and saves the PIR config value.
	 */
	@action
	async savePirConfig(configKey, fieldKey) {
		const currentValue = this.getConfigValue(configKey, fieldKey);
		const newValue = !currentValue;

		try {
			const payload = this.buildConfigPayload(configKey, fieldKey, newValue);
			const updated = await pirConfigRequest(
				this.fetch,
				this.workspaceId,
				'PUT',
				payload
			);
			this.pirConfig = updated;

			const status = newValue ? 'enable_success' : 'disable_success';
			this.flashMessages.success(
				this.intl.t(
					`fs.post_incident_report.manage.settings.${configKey}.${status}`
				)
			);
		} catch (error) {
			// revert locally in case of failure
			this.pirConfig = this.buildConfigPayload(
				configKey,
				fieldKey,
				currentValue
			);
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}
}
