import ApplicationRoute from 'freshservice/routes/application';
import { inject as service } from '@ember/service';
// required by msp
import fetchFieldsAndDefineCustomFragByType from 'freshservice/utils/define-custom-frag-by-type';
import ClientCustomField from 'freshservice/models/fragments/workspace/custom-field';
import { DATA_TYPES } from 'freshservice/constants/clients/common';

export default class MSPApplicationRoute extends ApplicationRoute {
    @service store;
	@service flashMessages;

    async loadInitResources(currentLocale) {
        return Promise.allSettled([
            this._loadTranslations(currentLocale),
            this._loadMSPWorkspaceModel()
        ]);
    }

    async _loadMSPWorkspaceModel() {
		try {
			window.RUMMetricsTimer && window.RUMMetricsTimer.start('client_fields_custom_fragments');
			await fetchFieldsAndDefineCustomFragByType({
				module: 'workspace',
				customFieldFragment: ClientCustomField,
				store: this.store,
				dataTypes: DATA_TYPES,
			})
			window.RUMMetricsTimer && window.RUMMetricsTimer.stop('client_fields_custom_fragments');
		} catch(error) {
			/* istanbul ignore next */
			if(window.I18n) {
				this.flashMessages.danger(
					window.I18n.customTranslate("js_translations.integrations.jira.unknownError")
				);
			}
		}
	}
}