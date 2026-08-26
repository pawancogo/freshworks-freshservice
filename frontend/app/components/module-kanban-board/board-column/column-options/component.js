import Component from '@glimmer/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class ModuleKanbanBoardBoardColumnColumnOptionsComponent extends Component {
	@service currentUser;

	columnOrder;

	@tracked isColPosUpdatePopupActive = false;
	@tracked disableSaveBtn = true;
	@tracked selectedColPosition = this.initialColumnPosition;

	get isModernPage() {
		return window.mode === 'modern-ui';
	}

	get columnPositionOptions() {
		let columnCount = this.args.columnMappings.length;
		return Array.from({length: columnCount}, (_, i) => i + 1)
	}

	@action
	closeColumnPopup(dropdown, e) {
		dropdown.actions.close(e, true);
	}

	@action
	resetToInitialState(){
		this.selectedColPosition = this.args.columnOrder.indexOf(this.args.column.id) + 1;
		this.disableSaveBtn = true;
		this.isColPosUpdatePopupActive = false;
	}

	@action
	applyNewColumnPosition(dropdown) {
		this.args.boardColumnPositionUpdate(this.columnOrder);
		dropdown.actions.close();
	}

	@action
	onBoardColumnPositionChange(column, currentPos, newPos) {
		this.disableSaveBtn = false;
		this.selectedColPosition = newPos;
		currentPos = currentPos - 1;
		newPos = newPos - 1;

		let newColumnGroupOrder = [...this.args.columnOrder];
		newColumnGroupOrder.splice(currentPos, 1);
		newColumnGroupOrder.splice(newPos, 0, column.id);

		this.columnOrder = newColumnGroupOrder
	}
}
