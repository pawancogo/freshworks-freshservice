import Component from "@glimmer/component";
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { inject as service } from "@ember/service";

export default class ModuleAmsImpactedServicesCellComponent extends Component {
  
	@service currentAccount;

	@reads('args.assets.firstObject') firstAsset;

  get balanceAssetsCount() {
		return this.args.assets.length - 1;
	}

	get isMultiWsMode() {
		return this.currentAccount.isMultiWorkspaceMode;
	}

	get serviceUrl() {
		if (this.currentAccount.isD42Enabled && this.firstAsset) {
			return `/itam/core/businessservice/${this.firstAsset.id}/`;
		}
		return null;
	}

  @action
  onShowMore() {
    this.args.onShowMore?.();
  }
}