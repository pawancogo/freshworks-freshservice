import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class PoAssociations extends Component {
	@tracked selectedItem = null;
	@tracked isFormOpen = false;
	@tracked isListModalOpen = false;
	@tracked isAssetModalOpen = false;
	@tracked productCount = 0;

	resetProp() {
		this.selectedItem = null;

		this.isFormOpen = false;
		this.isListModalOpen = false;
		this.isAssetModalOpen = false;
	}

	@action
	openProductModal(item) {
		if(item.in_progress) return;
		this.selectedItem = item;
		this.isFormOpen = true;
	}

	@action
	backToProductList() {
		this.isFormOpen = false;
		this.isAssetModalOpen = false;
	}

	@action
	closeModal() {
		this.resetProp();
	}

	@action
	resetProperties() {
		this.resetProp();
	}

    @action
	setProductCount(count) {
		this.productCount = count;
	}
}
