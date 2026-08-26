import Component from '@glimmer/component';
import { get } from '@ember/object';

export default class PendingItemCell extends Component {

	get pendingValue(){
		const model = this.args.row.content;
		const remainingQty = get(model, "quantity") - get(model, "received");
		return remainingQty;
	}
}
