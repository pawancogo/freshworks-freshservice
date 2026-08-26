import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';

export default class ProductList extends Component {
	@tracked productList;

	get purchaseOrder() {
		return this.args.purchaseOrder;
	}

	constructor() {
		super(...arguments);

		this.loadProducts.perform(this.args.purchaseOrderId);
	}

	@(task(function*() {
		let response = yield this.purchaseOrder.getProducts();
		this.productList = response.products.filter(item => item.associated_assets_count != item.total_count);
		this.args.onProductListChanges(this.productList.length);
		return response.products;
	}).restartable()) loadProducts;
}