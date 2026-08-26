import Component from '@glimmer/component';
import { action } from '@ember/object';
import { COMPONENT_TYPES } from 'freshservice/constants/admin/status-page/common';
import { SERVICE_COMPONENTS } from 'freshservice/utils/status-page';

/**
 * Usage: <Admin::StatusPage::ServiceReorder::List
 *        @serviceComponents = {{this.statusPage.components}}
          @statusPageModel = {{@model}}
          @setSaveButtonDisabledValue = {{this.setSaveButtonDisabledValue}}
 *        />
 *    @serviceComponents: Array<status-group | status-service>
 *    @statusPageModel: Object
 *    @setSaveButtonDisabledValue: function to disable/enable save button
 */
export default class AdminStatusPageServiceReorderListComponent extends Component {
	setNoDropAreaProperty(components = []) {
		components.forEach((comp) => {
			if(comp.typeId === COMPONENT_TYPES.GROUP) {
				comp.setProperties({
					isNoDropArea: true
				});
				this.setNoDropAreaProperty(comp.components)
			}
		});
	}

	resetNoDropAreaProperty(components = []) {
		components.forEach((comp) => {
			if(comp.typeId === COMPONENT_TYPES.GROUP) {
				comp.setProperties({
					isNoDropArea: false
				});
				this.resetNoDropAreaProperty(comp.components)
			}
		});
	}

	/**
	 * This action will trigger on drag end
	 * if both source and target items are same then do nothing
	 * do not allow to drop if target is a group and dragged item is a group having a subgroup
	 * or if target is a subgroup and source is either group/subgroup
	 * update the draggedItem properties parentComponents, parent, isSubGroup after drag end
	 */
	@action
	dragEndAction({ sourceList, sourceIndex, targetList, targetIndex, targetArgs }) {
		this.resetNoDropAreaProperty(this.args.serviceComponents);
    if (sourceList === targetList && sourceIndex === targetIndex) {
			return;
		}

		let draggedItem = sourceList.objectAt(sourceIndex);

		// checking if target is a group and dragged item is a group having a subgroup
		// or if target is a subgroup and source is either group/subgroup
		if (
			draggedItem.typeId === COMPONENT_TYPES.GROUP &&
			((targetArgs.parent && SERVICE_COMPONENTS.hasSubgroup(draggedItem)) ||
				targetArgs.parent?.parent)
		) {
			return;
		}

		sourceList.removeAt(sourceIndex);
		targetList.insertAt(targetIndex, draggedItem);

		const isTargetItemAGroup = targetArgs.parent?.typeId === COMPONENT_TYPES.GROUP;
		// dragged item becomes subgroup if it is placed in a group
		const isSubGroup = draggedItem.typeId === COMPONENT_TYPES.GROUP && isTargetItemAGroup; 

		// updating parent and its components of the dragged item
		draggedItem.setProperties({
			parentComponents: targetList,
			parent: targetArgs.parent,
			isSubGroup
		});
		this.args.setSaveButtonDisabledValue(false);
	}

	/**
	 * This action is triggered when a drag action is started
	 * if draggedItem is a group/subgroup, then we are setting no drag area property to the item
	 */
	@action
	dragStartAction({ draggedItem }) {
		this.resetNoDropAreaProperty(this.args.serviceComponents);
		if(draggedItem.typeId === COMPONENT_TYPES.SERVICE) return;
		if(SERVICE_COMPONENTS.hasSubgroup(draggedItem)) {
			this.setNoDropAreaProperty(this.args.serviceComponents);
		} else {
			// get subgroups from the groups 
			const subgroups = SERVICE_COMPONENTS.getSubgroupsFromServiceComponents(this.args.serviceComponents);
			this.setNoDropAreaProperty(subgroups);
		}
	}
}