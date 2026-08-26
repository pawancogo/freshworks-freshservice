import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';

import { getTableConfig } from 'freshservice/constants/admin/document-templates/form';
import { REACT_COMPONENTS_MAP, LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';

export default class AdminDocumentTemplatesFormPlaceholderListComponent extends Component {
	@reads('args.placeholderList') placeholderList;
	@reads('args.showDataTypeNotSelectedWarning') showFieldTypeNotSelectedWarningModal;
	@reads('args.showDropdownChoicesErrorOnFields') showDropdownChoicesErrorOnFields;
	@reads('args.modalSchema') modalSchema;

	@service intl;

	@tracked openConfigureDropdownChoicesPanel = false;
	@tracked currentSelectedDropdown;
	@tracked showDataTypeChangeConfirmModal = false;

	columns = getTableConfig(this.intl);
	page = 1;
	messagePort;
	dropdownChoicesData;
	currentlyChangedDataTypeField;
	currentlyChangedDataTypeFieldOldData;

	get reactWidgetComponentMap() {
		return REACT_COMPONENTS_MAP['configureDropdownChoices'];
	}

	get tableWrapperClass() {
		let classes = ['ember-table-wrapper', 'placeholder-fields-list-table'];
		if (this.args.showDataTypeNotSelectedErrorOnFields) {
			classes.push('show-unselected-field-type-error');
		}
		if (this.showDropdownChoicesErrorOnFields) {
			classes.push('show-dropdown-choices-error');
		}
		return classes.join(' ');
	}

	get moduleConfig() {
		return {
			module: 'placeholder_list',
			moduleSchema: this.args.modalSchema,
			showDropdownChoicesErrorOnFields: this.showDropdownChoicesErrorOnFields,
			onConfigureChoices: this.onConfigureChoices.bind(this),
			onDataTypeChange: this.onDataTypeChange.bind(this)
		}
	}

	@action
	onConfigureChoices(row) {
		this.currentSelectedDropdown = row;
		// Convert fragment properties to plain objects for postMessage serialization
		this.dropdownChoicesData = {
			label: row.label,
			choices: row.choices ? [...row.choices] : [],
			fieldOptions: row.fieldOptions ? { ...row.fieldOptions } : {}
		};

		this.openConfigureDropdownChoicesPanel = true;
		this.updateReactComponentProps();
	}

	// Callback that gets called when data type is changed
	@action
	onDataTypeChange(currentField, currentFieldWithOldData) {
		this.currentlyChangedDataTypeField = currentField;
		this.currentlyChangedDataTypeFieldOldData = currentFieldWithOldData;
		// Show confirm modal only for the first time data type change, since we are changing the saved data only on the first time.
		if(currentField._id && !this.modalSchema.form.deleted_field_ids.includes(currentField._id)) {
			this.showDataTypeChangeConfirmModal = true;
		} else {
			this.currentlyChangedDataTypeField.choices = [];
			this.currentlyChangedDataTypeField.fieldOptions = {};
		}
	}

	get reactComponentProps() {
		return {
			isOpen: this.openConfigureDropdownChoicesPanel,
			onSave: this.onSaveConfigureDropdownChoices,
			onClose: this.closeConfigureDropdownChoicesPanel,
			isEditPage: this.args.isEditPage
		};
	}

	updateReactComponentProps() {
		if (this.messagePort) {
			// Only send serializable data (no functions) via postMessage
			this.messagePort.postMessage({
				action: 'updateFieldData',
				payload: {
					isOpen: this.openConfigureDropdownChoicesPanel,
					fieldData: this.dropdownChoicesData
				}
			});
		} else {
			console.warn('messagePort not available yet');
		}
	}

	@action
	eventLifecycleCallback(message, messagePort) {
		const action = message?.action;
		if (action === LIFECYCLE_EVENTS.componentMounted) {
			// Store messagePort for sending prop updates later
			this.messagePort = messagePort;
		}
	}

	getDeletedChoicesIds(dropdownData) {
		const deletedChoicesIds = [];
		const savedChoices = dropdownData.choices;

		this.currentSelectedDropdown.choices.forEach(choice => {
			if(choice.id && !savedChoices.some(savedChoice => savedChoice.id === choice.id)) {
				deletedChoicesIds.push(choice.id);
			}
		});

		return deletedChoicesIds;
	}

	@action
	onSaveConfigureDropdownChoices(choicesOrDataSource) {
		const isDataTypeChanged = this.currentSelectedDropdown.type !== choicesOrDataSource.type;
		// If the data type is changed, add the field to the deleted field ids array, so that it will be created as new field in the form.
		// New field won't have _id, so we need to check for it.
		if(isDataTypeChanged && this.currentSelectedDropdown._id) {
			this.modalSchema.form.deleted_field_ids.push(this.currentSelectedDropdown._id);
		}
		if (choicesOrDataSource.choices) {
			this.currentSelectedDropdown.type = 'dropdown';
			this.currentSelectedDropdown.deleted_choice_ids = this.getDeletedChoicesIds(choicesOrDataSource);
			this.currentSelectedDropdown.choices = choicesOrDataSource.choices;
			this.currentSelectedDropdown.fieldOptions = {};
		} else {
			this.currentSelectedDropdown.type = 'lookup';
			this.currentSelectedDropdown.fieldOptions.data_source = choicesOrDataSource.selectedDataSource;
			this.currentSelectedDropdown.fieldOptions.display_attribute = choicesOrDataSource.selectedDisplayValue;
			this.currentSelectedDropdown.choices = [];
		}
		this.closeConfigureDropdownChoicesPanel();
	}

	@action
	closeConfigureDropdownChoicesPanel() {
		this.openConfigureDropdownChoicesPanel = false;
		this.updateReactComponentProps();
	}

	@action
	onSubmitChangeDataType() {
		this.showDataTypeChangeConfirmModal = false;
		// Add the field to the deleted field ids array, so that it will be created as new field in the form.
		this.modalSchema.form.deleted_field_ids.push(this.currentlyChangedDataTypeField._id);
		// If the old data type was dropdown, reset the choices and field options
		this.currentlyChangedDataTypeField.choices = [];
		this.currentlyChangedDataTypeField.fieldOptions = {}
	}

	@action
	onCancelChangeDataType() {
		this.showDataTypeChangeConfirmModal = false;
		// Revert to old data type, when data type change is cancelled
		this.currentlyChangedDataTypeField.type = this.currentlyChangedDataTypeFieldOldData.type;

	}

	// TODO: For accessibility, add shortcuts handler for the placeholder list table
	@action shortcutsHandler() {}
}
