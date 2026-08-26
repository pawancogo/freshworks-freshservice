import Component from "@glimmer/component";

export default class UiComponentLongBreadcrumbDropdown extends Component {
	get ddBreadcrumbs() {
		return this.args.ddBreadcrumbs;
	}
}
