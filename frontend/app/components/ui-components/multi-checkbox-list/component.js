import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { jsonStringify } from 'freshservice/utils/common';

export default class MultiCheckboxlIstComponent extends Component {
	@tracked selectAll = false;

	get columns() {
		return [{ name: '', valuePath: 'list'}];
	}

	get listRows() {
		return this.args.data.map(item => ({
			list : item
		}))
	}

	get selectedItemCount() {
		return this.args.data.filter(item => item.selected && !item.disabled).length;
	}

	@action
	toggleCheckBox(selectAll, cell) {
		let updatedData = JSON.parse(jsonStringify(this.args.data));
		if(selectAll) {
			this.selectAll = this.selectedItemCount ? false : !this.selectAll;
			updatedData.forEach(item => {
				if(!item.disabled) {
					item.selected = this.selectAll;
				}
			});
		}
		else {
			const selectedItem = updatedData.find(item => item[this.args.listUniqueField] === cell[this.args.listUniqueField]);
			selectedItem.selected = !selectedItem.selected;
		}
		this.args.updateFn(updatedData);
	}

	@action
	onLoadMore() {
		this.selectAll = false;
		this.args.loadMoreData?.();
	}
}
