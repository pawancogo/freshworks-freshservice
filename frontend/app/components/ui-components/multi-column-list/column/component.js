import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class UiComponentsMultiColumnListColumnComponent extends Component {
	@tracked activeRow;

	get column(){
		return this.args.column;
	}

	get rowIdProperty(){
		return this.column.rowIdProperty;
	}

	get hasRows(){
		return this.column.rows?.length;
	}

	get columnContainerClass(){
		const classNames = 'column-container';
		return this.column.customClass ? `${classNames} ${this.column.customClass}` : classNames;
	}

	@action
	onRowSelect(row, event){
		if(!this.column.isMultiSelect){
			this.activeRow=row[this.rowIdProperty];
		}

		this.args.onRowSelect?.(this.column, row, event);
	}
}
