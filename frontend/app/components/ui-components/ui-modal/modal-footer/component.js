import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class modalFooterComponent extends Component {
	@action
	submitAction() {
		this.args.submitAction();
	}
	
	@action
	closeModel() {
		this.args.closeModel();
	}
}