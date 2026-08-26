import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

export default class AppComponentsAssociateAssetsModalD42TableComponent extends Component {
	@service intl;

	get columns() {
		return [
			{ key: 'name', label: this.intl.t('fs.common.name'), propertyName: 'name' },
			{ key: 'location', label: this.intl.t('fs.common.location'), propertyName: 'locationName' }
		];
	}

	@action
	handleAssetSelect(asset, event) {
		if (event.target.checked) {
			this.args.onAssetSelect?.(asset);
		}
	}
}
