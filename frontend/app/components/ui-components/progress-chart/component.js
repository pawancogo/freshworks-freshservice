import Component from '@glimmer/component';
import { action } from '@ember/object';

const DEFAULT_OPTIONS = {
	strokeWidth: 6,
	animation: true,
	backgroundColor: '#EBEFF3',
	progressColour: '#039BE5',
	overflowColour: '#EF263C'
}

export default class progressChart extends Component {

	get options() {
		return {...DEFAULT_OPTIONS, ...this.args.options};
	}

	@action
	onChartClick(data) {
		this.args?.onChartClick(data);
	}

}
