import Component from '@glimmer/component';
import { run } from '@ember/runloop';
import { A } from '@ember/array';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

const DIR_ASCENDING = 'asc';
const DIR_DESCENDING = 'desc';

export default class SortDropdownComponent extends Component {
	sortDirections = [DIR_ASCENDING, DIR_DESCENDING];

	@tracked searchTerm = '';

	get columns() {
		return this.args.columns || [];
	}

	get sortableColumns() {
		let sortableColumns = A(this.columns);
		if(!this.args.searchEnabled) return sortableColumns;

		if (this.searchTerm.trim().length > 0) {
			const searchTerm = this.searchTerm.trim().toLowerCase();
			return sortableColumns.filter(({ label })=> label.toLowerCase().includes(searchTerm));
		}

		return sortableColumns;
	}

	get sortedByColumnLabel() {
		let sortedBy =  A(this.columns)?.find(
			(column) => column.sortKey === this.args.sortBy
		);
		return sortedBy?.label || '';
	}

	getColumnData(attr, value) {
		return this.sortableColumns.find((column) => column[attr] === value);
	}

	@action
	clearSearchBox() {
		this.searchTerm = '';
	}

	closeDropdown(dropdown) {
		run.next(() => {
			dropdown.actions.close();
		});
	}

	@action
	onSelect(type, value, dropdown) {
		if (type === 'attr') {
			this.args.onSort([
				{
					sortKey: value.sortKey,
					valuePath: this.getColumnData('sortKey', value.sortKey).valuePath,
					isAscending: this.args.sortDir === DIR_ASCENDING,
				},
			]);
		} else if (type === 'dir') {
			this.args.onSort([
				{
					sortKey: this.args.sortBy,
					valuePath: this.getColumnData('sortKey', this.args.sortBy).valuePath,
					isAscending: value === DIR_ASCENDING,
				},
			]);
		}

		this.closeDropdown(dropdown);
	}
}
