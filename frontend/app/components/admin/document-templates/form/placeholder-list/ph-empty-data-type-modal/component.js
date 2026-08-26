import Component from '@glimmer/component';

export default class AdminDocumentTemplatesFormPhEmptyDataTypeModalComponent extends Component {

	get fieldTypeNotSelectedCount() {
		return this.args.placeholderList.filter(field => !field.type).length;
	}
}
