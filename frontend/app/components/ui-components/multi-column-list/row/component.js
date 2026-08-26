import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class UiComponentsMultiColumnListRowComponent extends Component {
	get row(){
		return this.args.row;
	}

	get column(){
		return this.args.column
	}

	get rowId(){
		return this.row[this.column.rowIdProperty];
	}

	get rowTitle(){
		return this.row[this.column.rowTitleProperty]
	}

	get rowCheckedProperty(){
		return this.column.rowCheckedProperty;
	}

	get isActiveRow(){
		return this.args.activeRow===this.rowId;
	}

	get rowButtonClass(){
		const classNames='btn-ghost';
		return this.isActiveRow ? `${classNames} active` : classNames;
	}

	get rowTitleAttr(){
		return this.column.isRowTitleHTML ? '' : this.rowTitle;
	}

	@action
	onCheckboxChange(event){
		this.args.onRowSelect?.(this.row, event);
	}
}
