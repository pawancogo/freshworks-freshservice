import Component from '@glimmer/component';

export default class SpacingComponent extends Component {
	get spacingType() {
		return this.args.spacingType || 'margin';
	}
}