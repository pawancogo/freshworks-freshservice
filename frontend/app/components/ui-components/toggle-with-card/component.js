import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class ToggleWithCard extends Component {
	@action
	onClickToggleCard() {
		this.args.onToggleCardChange(this.args.option);
	}
}
