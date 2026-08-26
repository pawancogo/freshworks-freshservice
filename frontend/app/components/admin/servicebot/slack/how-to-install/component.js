import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class ServicebotHowToInstallComponent extends Component {
	@service intl;
	@service currentAccount;

	virtualAgent = this.intl.t(`fs.servicebot.${this.currentAccount.hasTempFeature('mee_legacy_va_migrate') ? 'freddy_ai_agent' :'virtual_agent'}`);
}
