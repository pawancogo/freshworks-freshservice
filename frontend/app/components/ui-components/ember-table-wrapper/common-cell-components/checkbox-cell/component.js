import Component from '@glimmer/component';
import { v4 } from 'uuid';
import { isPresent } from '@ember/utils';

export default class UiComponentsEmberTableWrapperCommonCellComponentsCheckboxCellComponent extends Component {
	idSuffix = null;

	constructor() {
		super(...arguments);
		this.idSuffix = v4();
	}

	// triggered when select all is selected, and computed whether to select current row
	get isSelected() {
		return (
			!this.args.disabled &&
			isPresent(
				this.args.selectedRows.find((row) => row.id === this.args.row.id)
			)
		);
	}

	get checkBoxHintValue() {
		if(this.args.column?.checkboxHint) {
			return this.args.row[this.args.column.checkboxHint];
		}
		return '';
	}

	get isDisabled() {
		return this.args.disabled || this.args.column?.isSelectionDisabled || (this.args.row.canSelect === false);
	}
}
