import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class ModuleAmsServicesListStatusComponent extends Component {

	@service store;

	get assetType() {
		const serviceType = this.store.peekRecord('asset-type', this.args.value);
		return serviceType?.name || '-';
	}
}
