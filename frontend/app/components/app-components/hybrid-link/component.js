import Component from '@glimmer/component';

export default class AppComponentsHybridLink extends Component {
	// This will be used for modern transition to react.
	get modernTransition() {
		return JSON.stringify({
			name: this.args.route,
		});
	}
}
