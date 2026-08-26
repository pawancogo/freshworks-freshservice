import Component from '@glimmer/component';
import { action } from "@ember/object";

export default class FeaturesComponent extends Component {
	@action
	showFeature(feature) {
		if (this.args.showFeature) {
			this.args.showFeature(feature);
		}
	}
}
