import Component from '@glimmer/component';

import { A } from '@ember/array';
import { action } from "@ember/object";
import { inject as service } from '@ember/service';

export default class ModuleWorkloadsManageAssignmentSliderListEntitySwitcherComponent extends Component {
	@service('workload') workloadService;

	get selectedEntity() {
		return this.entityTypes.findBy('value', this.args.currentEntity) || this.entityTypes.firstObject;
	}

	get entityTypes() {
		if (this.args.hideEntity) {
			return A(this.workloadService.getAllowedEntityTypes(this.args.showAllEntityTypeOption).filter(type => type.value !== this.args.hideEntity))
		}
		return A(this.workloadService.getAllowedEntityTypes(this.args.showAllEntityTypeOption))
	}

	@action
	selectEntityType(entity, dropdown) {
		this.args.onChangeEntityType(entity.value);
		dropdown.actions.close();
	}
}
