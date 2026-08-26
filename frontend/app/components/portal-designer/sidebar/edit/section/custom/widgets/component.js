import Component from '@glimmer/component';

import { action } from '@ember/object';

import { WIDGETS } from 'freshservice/constants/portal-designer';

export default class WidgetsComponent extends Component {
	get widgets() {
		if(this.args.widgets) {
			return WIDGETS.filter(widget => this.args.widgets.includes(widget.name));
		}
		return WIDGETS;
	}

	@action
	onDragstart(event) {
		const widgetName = event.target.dataset.widgetName;

		/**
		 * The widget name is required on dragover to draw the drop zone border.
		 * 
		 * The dragover event object contains drag data types only and not drag data,
		 * and drag data types' order may not be reliable.
		 * 
		 * Therefore concatenate '-widget' to the widget name and set the drag data type as such, so that the widget name * can be found by the '-widget' suffix and the suffix can be removed.
		 */
		event.dataTransfer.setData(`${widgetName}-widget`, true);
		event.dataTransfer.setData('ce-droppable', 'true');
	}
}