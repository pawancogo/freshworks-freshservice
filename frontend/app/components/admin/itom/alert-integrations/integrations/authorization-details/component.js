import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { alias, reads } from 'macro-decorators';

export default class MonitoringToolAuthorizationDetailsComponent extends Component {
	@service intl;

	@alias('args.integration') integration;

	@reads('args.isListPage') isListPage;

	get authHeaderTitle() {
		return this.args.title || this.intl.t('fs.ams.admin.alert_integration.manage.authorization_details.title');
	}

	get supportLinkContent() {
		if (this.isListPage) {
			return this.intl.t('fs.ams.admin.alert_integration.configure', { name: this.integration.name })
		}
		return this.intl.t('fs.ams.admin.alert_integration.configure_new', { integration_name: this.integration.name })
	}
}
