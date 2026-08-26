import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';

export default class updateExisting extends Component {
	@service fetch;

	@tracked selectedAsset = null;

	get productId() {
		return this.args.product.id;
	}

	get assets() {
		return this.loadAssets.lastPerformed.value;
	}

	constructor() {
		super(...arguments);

		this.loadAssets.perform();
	}

	@action
	selectAsset(id){
		this.selectedAsset = id;
	}

	@(task(function*() {
		let URL = `assets?include=type_fields&query=product_id:${this.productId}&source=1`;

		let response = yield this.fetch.request(URL, {}, false);
		return response.assets;
	}).drop()) loadAssets;
}
