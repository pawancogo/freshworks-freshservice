import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { run } from '@ember/runloop';
import { COMPONENT_TYPES } from 'freshservice/constants/admin/status-page/common';

export default class AdminStatusPageServiceGroupGroupRowComponent extends Component {

	@tracked stateModel = {};
	@tracked isEditSubgroupModalOpen = false;
	@tracked isEditGroupModalOpen = false;
	@tracked isGroup = false;

	get togglePosition() {
		return this.args.togglePosition
			|| (this.args.isSelectable || !this.args.isEditable ? 'right' : 'left')
	}

	constructor() {
		super(...arguments);
		this.stateModel = {
			id: this.args.model.id,
			isSelected: this.args.parentStateModel.isSelected,
			isPartial: false,
			isExpanded: true,
			typeId: this.args.model.typeId,
			components: []
		};
		this.args.parentStateModel.components[this.args.index] = this.stateModel;
		if(!this.args.model.statusGroup.content) {
			set(this, 'isGroup', true);
		}
	}
	/**
	 * When the child group or service got select or unselected. This function will get called.
	 */
	@action
	updateState() {
		const selectedChild = this.stateModel.components.filter(comp => comp.isSelected);
		// If selected children is equal children length.
		const isSelectedNew = selectedChild.length === this.stateModel.components.length;
		// Check any child group is partially selected.
		const hasPartialSelection = this.stateModel.components.some(comp => comp.isPartial);
		// Compute isPartialNew with isSelectedNew and hasPartials of children
		const isPartialNew = hasPartialSelection || (selectedChild.length && !isSelectedNew);
		const isUpdateRequired = this.stateModel.isSelected !== isSelectedNew || this.stateModel.isPartial !== isPartialNew;
		set(this.stateModel, 'isSelected', isSelectedNew);
		set(this.stateModel, 'isPartial', isPartialNew);
		isUpdateRequired && this.args.updateParentState?.();
	}

	@action
	onHeaderClick(e) {
		if (!e.target.classList.contains('toggle-icon')) {
			e.stopImmediatePropagation();
		} else if (e.isTrusted) {
			run.next(() => {
				set(this.stateModel, 'isExpanded', !this.stateModel.isExpanded);
				if (this.args.parentStateModel.isRoot) {
					const groupComps = this.args.parentStateModel.components.filter(comp => comp.typeId === COMPONENT_TYPES.GROUP)
					const isAllExpanded = groupComps.every(comp => comp.isExpanded);
					const isAllCollapsed = groupComps.every(comp => !comp.isExpanded);
					if (isAllExpanded || isAllCollapsed)
						set(this.args.parentStateModel, 'isExpanded', this.stateModel.isExpanded);
				}
			});
		}
	}
	@action
	onSelect(e) {
		const isSelected = e.target.checked
		this.args.setIsSelected(this.stateModel, isSelected);
		this.args.updateParentState?.();
		this.args.onSelect(this.args.model, isSelected);
	}

	@action
	toggleAccordion(ele) {
		if (ele.querySelector('.ui-accordion-header-trigger').ariaExpanded !== String(this.stateModel.isExpanded)) {
			ele.querySelector('.toggle-icon').click();
		}
	}

	@action
	onGroupEdit(event) {
		event.stopPropagation(); // to stop same event propagation on the accordion
		if(this.isGroup) {
			set(this, 'isEditGroupModalOpen', true);
		} else {
			set(this, 'isEditSubgroupModalOpen', true);
		}
	}

	@action
	closeSubgroupModal() {
		this.isEditSubgroupModalOpen = false;
	}

	@action
	closeGroupModal() {
		this.isEditGroupModalOpen = false;
	}

}
