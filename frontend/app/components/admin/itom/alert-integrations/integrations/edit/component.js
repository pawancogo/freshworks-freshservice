import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';

export default class AdminItomAlertIntegrationEdit extends Component {
	@service currentAccount;
	@tracked payloadMappingPort = null;

	@action
	onReceivePort(port) {
		set(this, 'payloadMappingPort', port);
	}

	willDestroy() {
		if (this.payloadMappingPort) {
			this.payloadMappingPort.close();
		}
		super.willDestroy(...arguments);
	}
}
