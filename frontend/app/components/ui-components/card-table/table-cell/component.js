import Component from '@glimmer/component';

export default class UiComponentsCardTableTableCell extends Component {
	get style() {
		let styles = [];
		if (this.args.width) {
			styles.push(`width: ${this.args.width}`);
			styles.push(`min-width: ${this.args.width}`);
			styles.push(`max-width: ${this.args.width}`);
		}
		return styles.join('; ');
	}
}
