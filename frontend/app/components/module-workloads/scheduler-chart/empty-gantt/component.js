import Component from '@glimmer/component'
import { action } from '@ember/object';


export default class ModuleWorkloadsSchedulerChartEmptyGanttComponent extends Component {

	@action
	updateCurrentUser(currentSection) {
		if (currentSection && ('sectionId' in currentSection.dataset)) {
			this.args.toggleSlider(currentSection.dataset.sectionId.replace('_count', ''));
		}
	}
}
