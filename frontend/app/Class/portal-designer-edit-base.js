import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class PortalDesignerEditBaseComponent extends Component {
	@service('portal-builder') builder;

	selection = this.builder.selection;

	constructor() {
		super(...arguments);

		/* In portal builder, for editor components, on first render, the selection data (which is tracked) is set in constructor
		 * whereas when the editor component is unchanged on selection, e.g. toggling between two custom sections, the selection
		 * data is set on selection. This prevents rerendering before the first render
		 */
		if (!this.args.selectionData) return;
		this.selection.data = this.args.selectionData;
	}
}