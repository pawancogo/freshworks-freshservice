import { getOwner } from '@ember/application';
import EmberObject, { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { buildValidations, validator } from 'ember-cp-validations';

/**
 *
 * Checkout this link to know the reason for implementing this component
 * https://confluence.freshworks.com/pages/viewpage.action?spaceKey=FRES&title=Client+Autocomplete+Dropdown-+Tech+Approach+spec
 *
 * ### args.propertyName
 * Parent model property name
 *
 * ### args.formScope
 * Pass parent form scope if this component used inside the fs-form-serv component
 *
 * ### args.schema
 * Use same field configurations of the auto-complete, and extend that with below options
 *
 * ```json
 *{
 *	inputType: "render-component",
 *	link: "/search/autocomplete/workspaces",
 *	fieldOptions: {
 *		componentPath: 'form-fields/autocomplete-control-model', // path to this component
 *		selectedOption: null,
 *		selectedOptions: null
 *	}
 *}
 * ```
 *
 * ### Example use case
 * Suppose you have a model like `ModelA`:
 *
 * ModelA {
 *   @attr('number') categoryId;
 *   @belongsTo('category', { async: false }) category;
 * }
 *
 * In this example, `ModelA` has a `categoryId` (a primitive number) and a `category` relationship
 * (a belongs-to relationship with the `Category` model).
 *
 * A normal `power-select` dropdown with the property 'categoryId' can be used to select a category,
 * and the `categoryId` will receive the value of the selected category (e.g., `2`).
 *
 * However, showing autocomplete control with the above model type has some issues.
 * The issue is that selected value from the autocomplete control will be an object and
 * cannot assigned to an primitive attribute 'categoryId'.
 *
 *
 * ### How It Works:
 * - The component allows you to select a `category` via an autocomplete control.
 * - It doesn't require changes to `ModelA`, meaning `categoryId` will still accept the primitive value (e.g., `2`).
 * - You can integrate it with a large list of categories without impacting your data model,
 *   as no new attributes are added to `ModelA`.
 */

export default class AutocompleteControlModelComponent extends Component {

	@service store;
	@tracked fieldModel;

	originalValue = null;
	fieldActions = null;

	MODEL_IDENTIFIER = this.args?.propertyName ?? 'details';

	get formSchema() {
		return this.args?.schema;
	}

	get formScope() {
		return this.args?.formScope;
	}

	get propertyName() {
		return this.args?.propertyName;
	}

	get fieldOptions() {
		return this.formSchema?.fieldOptions;
	}

	get multiple() {
		return this.formSchema?.fieldOptions?.multiple;
	}

	get selectedPropertyName () {
		return this.multiple ? 'selectedOptions' : 'selectedOption';
	}

	get showLabel() {
		return this.formSchema.showLabel ?? true;
	}

	get isEditable() {
		return this.formSchema.editable ?? true;
	}

	/**
	 * This callback will work with multi-select autocomplete only,
	 * and will not trigger if it is single select
	 */
	get onFieldChange() {
		return this.args?.onFieldChange;
	}

	constructor() {
		super(...arguments);
		if(!this.fieldModel) {
			this.fieldModel = EmberObject.create(getOwner(this).ownerInjection());
			this._setValidations();
			this._setDefaultValues();
			this._setFieldActions();
		}
	}

	@action
	onOptionChange(object, propertyName, value, ref) {
		this._updateValueInFieldOptions(value); // setting value in fieldoptions
		set(object, propertyName, value); // this is to set local object with selection
		if(this.formScope.update) {
			this.formScope.update(this.args.model, this.propertyName, value, ref);
		}
	}

	@action
	onFieldValueChange(_, __, value) {
		if(this.onFieldChange) {
			this.onFieldChange(this.args.model, this.propertyName, value);
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		set(this.fieldModel, this.MODEL_IDENTIFIER, this.originalValue);
		this._updateValueInFieldOptions(this.originalValue);
		this.originalValue = null;
		this.fieldActions = null;
	}

	_setValidations() {
		const validations = {};
		if(this.formSchema.required) {
			validations[this.MODEL_IDENTIFIER] = validator('presence', { presence: true });
		}
		if(Object.keys(validations).length > 0) {
			this.fieldModel.reopen(buildValidations(validations));
		}
	}

	_setDefaultValues() {
		const value = this.fieldOptions?.[this.selectedPropertyName] || null;
		this.originalValue = value;
		set(this.fieldModel, this.MODEL_IDENTIFIER, value);
	}

	_updateValueInFieldOptions(value) {
		set(this.args.schema.fieldOptions, this.selectedPropertyName, value );
	}

	_setFieldActions() {
		const fieldActionsPassed = this.args.fieldActions;
		if(fieldActionsPassed && fieldActionsPassed[this.propertyName]) {
			this.fieldActions = {
				[this.MODEL_IDENTIFIER]: fieldActionsPassed[this.propertyName]
			}
		}
	}
}
