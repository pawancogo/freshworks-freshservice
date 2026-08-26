import Component from '@glimmer/component';
import EmberObject, { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';

import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { buildFBAutocompleteSchema } from 'freshservice/utils/form-field-utils/autocomplete-field-config';
import { MSP_CLIENT_ID, DEFAULT_CLIENT_ID } from 'freshservice/constants/clients/common';

/**
 * Component for managing support email onboarding in the MSP module.
 * It allows users to set up a global support email and a client-specific support email.
 * The component fetches global email configurations and allows users to set up a client-specific email.
 * It also provides functionality to copy email addresses and update client information.
 */
export default class ModuleOnboardingSupportEmail extends Component {
	@service intl;
	@service store;
	@service flashMessages;

	@tracked copyTooltip = this.intl.t('fs.common.copy');
	@tracked globalEmailConfig;
	@tracked globalMailboxUrl;
	@tracked clientModelSchema = EmberObject.create({
		client: null
	});
	@tracked selectedClientId;
	globalEmailConfigsPath = `/ws/${GLOBAL_WORKSPACE_DISPLAY_ID}/admin/email_configs`;

	formScope = {
		update: this.updateClient.bind(this),
	};

	constructor() {
		super(...arguments);
		this.fetchGlobalEmailConfig.perform();
		this.clientModelSchema.set('client', this.store.peekRecord('workspace', MSP_CLIENT_ID));
		this.selectedClientId = this.clientModelSchema.client?.id;
	}

	get showLoader() {
		return this.fetchGlobalEmailConfig.isRunning;
	}

	get workspaceFieldConfig() {
		const field = {
			name: 'client',
			required: true,
			placeholder: this.intl.t('fs.common.placeholders.workspace'),
			label: this.intl.t('fs.common.workspace'),
			isWorkspaceField: true,
			model: this.clientModelSchema,
			showLabel: false,
			editable: true,
			fieldOptions: {
				selectedOption: this.clientModelSchema.client
			},
			fieldActions: {
				client: {
					overrideSearchResults: (_, options) => {
						return options.filter(option => +option.id !== DEFAULT_CLIENT_ID);
					}
				}
			},
			additionalParams: {
					state: 'active'
			}
		}
    return buildFBAutocompleteSchema({field});
  }

	get localEmailConfigPath() {
		return `/ws/${this.selectedClientId}/admin/email_configs`;
	}

	get globalEmailConfigEmail() {
		return this.globalEmailConfig?.replyEmail || '';
	}


	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	@action
	updateClient(model, propertyName, value) {
		this.clientModelSchema.set('client', value);
		this.selectedClientId = value?.id;
	}

	@(task(function* () {
		try {
			const emailConfigs = yield this.store.query('email-config', {
				workspace_id: GLOBAL_WORKSPACE_DISPLAY_ID
			});
			this.globalEmailConfig = emailConfigs?.find(config => config.primaryRole);
			this.globalMailboxUrl = `/ws/${GLOBAL_WORKSPACE_DISPLAY_ID}/admin/email_configs/${this.globalEmailConfig?.id}/edit`;
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop())
	fetchGlobalEmailConfig;

	@action
	onSuccessCopyLink() {
		this.copyTooltip = this.intl.t('fs.common.copied');
	}
}
