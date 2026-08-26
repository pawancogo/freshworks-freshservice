import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class ModuleAmsListTableComponentsAssetCellAssetLinkComponent extends Component {
	@service currentAccount;

	get serviceUrl() {
		if (this.currentAccount.isD42Enabled) {
			return `/itam/core/businessservice/${this.args.asset.id}/`;
		}
		return null;
	}
}
