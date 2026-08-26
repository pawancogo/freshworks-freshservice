import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

/**
	The sortable table header cell component, with sort indicator.
	This component renders the state of the sort on the column
	(ascending/descending/none) along with cell data.
*/
export default class SortableHeaderCell extends Component {
	@service intl;
	/**
    The API object passed in by the table header cell
    @argument columnMeta
    @required
    @type object
  */
	@reads('args.columnMeta', null) columnMeta;
	@reads('columnMeta.isSortable') isSortable;
	@reads('columnMeta.isSorted') isSorted;
	@reads('columnMeta.isSortedAsc') isSortedAsc;

	get sortOrderClass() {
		if (this.isSorted) {
			return this.isSortedAsc ? 'is-ascending' : 'is-descending';
		}
		return '';
	}
}
