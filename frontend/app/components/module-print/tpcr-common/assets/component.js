import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';

export default class ModulePrintAssetsComponent extends Component {

	@service store;

	assets;

	constructor(){
		super(...arguments);
		this.loadLinkedAssets.perform();
	}

	@(task(function * () {
		let response = yield this.args.model.fetchAssociatedAssets();
		this.assets = response.associated_assets;
		this.args.setDependencyAsLoaded('assets');
	}).drop()) loadLinkedAssets;

}
