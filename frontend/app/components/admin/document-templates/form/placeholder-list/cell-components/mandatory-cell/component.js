import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';

export default class AdminDocumentTemplatesFormPlaceholderListCellComponentsMandatoryCellComponent extends Component {
	@reads('args.row') row;

	@action onRequiredChange(e) {
		this.row.required = e.target.checked;
	}
}
