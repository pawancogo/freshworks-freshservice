import Component from '@glimmer/component';
import { reads } from 'macro-decorators';

/**
	The resizable table header cell component, with resize indicator.
*/
export default class SortableHeaderCell extends Component {
	/**
    The API object passed in by the table header cell
    @argument columnMeta
    @required
    @type object
  */
	@reads('args.columnMeta', null) columnMeta;

	@reads('columnMeta.isResizable') isResizable;
}
