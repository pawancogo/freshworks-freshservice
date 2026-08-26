import Component from '@glimmer/component';
import { get, computed } from '@ember/object';
import { inject as service } from "@ember/service";
import { action } from '@ember/object';

export default class ReceivedItemCell extends Component {
	@service intl;

	placeholder= 0;

	@computed('args.column')
	get column() {
		return this.args.column;
	}

	@computed('args.row')
	get row() {
		return this.args.row;
    }

	@action
	changeEditable() {
		this.row.content.set(this.column.valuePath, this.args.value);
    }


	get receivedValue(){
		return get(this.row, 'received');
	}

	@computed(`row.content.validations.attrs.currentReceived.isValid`)
	get error(){
		return !get(this.row.content.validations, "attrs")[this.column.valuePath].isValid;
	}

	@computed
	get isDisabled (){
		if(this.column.valuePath == 'currentReceived'){
			let currentRow = get(this.row, 'content');
			//Settng the field as disabled as all items have been received
			return currentRow.received == currentRow.quantity;
		}
		return false;

	}
}
