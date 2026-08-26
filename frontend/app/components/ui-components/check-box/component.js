import Component from "@glimmer/component";
import { inject as service } from "@ember/service";

export default class UiComponentsCheckBox extends Component {
	@service intl;

	showLabelOnSelected = this.args.showLabelOnSelected || false;
	showLabelOnUnSelected = this.args.showLabelOnUnSelected || true;
	fieldID = this.args.id || "ui-component-check-box-input";

	get computedLabel() {
		return (
			this.args.label ||
			this.intl.t("fs.components.multiselect_checkbox.select_all")
		);
	}
}
