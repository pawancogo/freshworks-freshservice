import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';
import { isPresent } from '@ember/utils';
import { placeholderDataTypeOptions } from 'freshservice/constants/admin/document-templates/form';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';

export default class AdminDocumentTemplatesFormPlaceholderListCellComponentsDataTypeCellComponent extends Component {
	@reads('args.row') row;
	@reads('args.options.config') config;
	@service intl;

	@tracked dataType = {type: ''};

	constructor() {
		super(...arguments);
		this.setDataType();
	}

	get dataTypeOptions() {
		return placeholderDataTypeOptions(this.intl);
	}

	get showDropdownChoicesError() {
		const isDropdownWithoutChoices = this.row.type === 'dropdown' && !isPresent(this.row.choices);

		const isLookupWithoutDataSource =
			this.row.type === 'lookup' &&
			(!this.row.fieldOptions || !this.row.fieldOptions.data_source);

		return this.config?.showDropdownChoicesErrorOnFields && (isDropdownWithoutChoices || isLookupWithoutDataSource);
	}

	get wrapperClass() {
		let classes = ['data-type-cell-wrapper'];
		if (!this.row.type) {
			classes.push('data-type-error');
		} if (this.showDropdownChoicesError) {
			classes.push('dropdown-choices-error');
		}
		return classes.join(' ');
	}

	@action
	setDataType() {
		const type = this.row.type === 'lookup' ? 'dropdown' : this.row.type;
		this.dataType = {type: type};
	}

	@action
	onDataTypeChange() {
		// Pass both old and new values to the callback
		const oldData = this.row.toJSON();
		this.row.type = this.dataType.type;
		this.config?.onDataTypeChange?.(this.row, oldData);
	}

	@action
	configureChoices() {
		this.config?.onConfigureChoices?.(this.row);
	}
}
