import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { filterBy } from '@ember/object/computed';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { action } from '@ember/object';
import { assign } from '@ember/polyfills';

import keyStrokes from 'freshservice/constants/keyboard-code-enums';

const TEXTFIELD_SEPARATORS = [',', ';', 'Enter'];


/**
  The `UiComponentsFormFieldsTextfieldMultiselectComponent` component free text multi select using pills.

	### 1. Sample component:
	_component.js_
	```javascript
		import Component from "@glimmer/component";
		import { tracked } from "@glimmer/tracking";

		import { action } from '@ember/object';

		export default class Tag extends Component {

			@tracked defaultValue = ['new', 'high']

			@action
			onSeverityUpdate(severityList){
				// You must assign back to `this.defaultValue`
				this.defaultValue = severityList;
			}
		}
	```
_template.hbs_
  ```handlebars
  <UiComponents::FormFields::TextfieldMultiselect
		@id                  = {{"tags-multiselect"}}
		@classNames          = "tags-values"
		@placeholderOptional = {{true}}
		@placeholder         = {{t "fs.common.tag"}}
		@dataList          	 = {{defaultValue}}
		@editable						 = {{true}}
		@onUpdate						 = {{fn this.onSeverityUpdate}}/>
	```
	### Params
	@id - Set `<div id='tags-multiselect' />` id for the container
	@classNames - Set `<div class='tags-values' />`  classes for the container
	@placeholderOptional - If you are passing placeholders then `true` otherwise `false`. Default `false`
	@placeholder - Placeholder text for input box. Default value is `Enter value`
	@dataList - Accept `[]`. The array of values either string or object.
	@editable	- if you dont want to add new value then `false` otherwise `true`. Default `false`
	@onUpdate - When the values get added, removed or updated this args function will get called.
							You must assign back to @dataList variable.

	If you having list values in object type then you must pass
	### 2. Sample component:
	_component.js_
	```javascript
		import Component from "@glimmer/component";
		import { tracked } from "@glimmer/tracking";

		import { action } from '@ember/object';

		export default class Tag extends Component {

			@tracked defaultValue = [{text: 'new', disable: true, tooltipText: 'Non-modifiable', tooltipClass:'small-font', isValis: true }, {text: 'high'}]
				@tracked fieldMap = {value: 'text'}

			@action
			onSeverityUpdate(severityList){
				// You must assign back to `this.defaultValue`
				this.defaultValue = severityList;
			}
		}
	```
	_template.hbs_
  ```handlebars
		<UiComponents::FormFields::TextfieldMultiselect
			@dataList  	 = {{this.defaultValue}}
			@fieldMap		 = {{this.fieldMap}}
			@onUpdate    = {{action "onSeverityUpdate"}}
			@editable    = {{false}} />
	```
	### Params
	@fieldMap - This will convert the `@dataList` to acceptable formate `{value: 'value', disable: 'disable', tooltipText: 'tooltipText'}`.
							You need to provide the mappping.

	*_attributes for `@fieldMap`_
	- value - Text displayed on pill.
	- disable - If you want to be pill non removeable then `true`. Default `false`.
	- tooltipText - The text should shown on `<UiComponents::TippyTooltip/>`. If text available then only tooltip will shown.

*/
export default class UiComponentsFormFieldsTextfieldMultiselectComponent extends Component {

	@service intl;

	@tracked isInputOnFocus = false;
	@tracked separators = A(TEXTFIELD_SEPARATORS);

	@filterBy('listDataValues', 'isValid', false) notValid;

	defaultFieldMap = {value: 'value', isValid: true, text: 'text', disable: 'disable', tooltipText: 'tooltipText'}
	element = null;

	get validationConfig() {
		return this.args.validationConfig;
	}

	get listDataValues(){
		let listValues = A([])
		if(this.dataList && this.dataList.length > 0){
			if(this.args.fieldMap){
				if(Object.keys(this.args.fieldMap).length > 0){
					listValues = this.dataListMapped;
				} else {
					listValues = this.dataList;
				}
			} else {
				listValues = this.dataListMapped;
			}
		}
		return listValues;
	}

	get fieldMap(){
		assign(this.defaultFieldMap, this.args.fieldMap);
		return this.defaultFieldMap;
	}

	get dataListMapped(){
		return this.dataList.map((ele) => {
			if(typeof ele === "object"){
				let newEle = {...ele};
				for(let key in this.fieldMap){
					newEle[key] = ele[this.fieldMap[key]]
					if(key == "isValid") {
						newEle[key] = (ele[key] === false) ? false : true;
					}
				}
				newEle.value = this.convertTextCase(newEle.value);

				return newEle;
			} else {
				return { value: this.convertTextCase(ele), isValid: true}
			}
		});
	}

	get dataList(){
		return this.args.dataList;
	}

	get placeholderText(){
		if(this.args.placeholderOptional && this.dataList && this.dataList.length) {
			return '';
		}
		return this.args.placeholder || this.intl.t("fs.components.textfield_multiselect.placeholder");
	}

	convertTextCase(text){
		if(this.args.letterCase === 'LOWER'){
			return String(text).toLowerCase();
		} else if(this.args.letterCase === 'UPPER'){
			return String(text).toUpperCase();
		}
		return text;
	}

	// Used for adding bulk values alone
	getValuesToAdd(targetData) {
		let newValues = [];
		let splitRegex = new RegExp(this.separators.join('|'));
		let arrValues = targetData.split(splitRegex);

		newValues = arrValues.map((value) => {
			let newValue = this.convertTextCase(value);
			newValue = newValue.trim();
			let isValid = this.isValid(newValue);

			if(newValue.length) {
				return { value: newValue, isValid };
			}
		})

		return newValues;
	}

	addValueToList(target) {
		let newValue = this.convertTextCase(target.value);
		newValue = newValue.trim();

		let isExist =  this.includes(newValue);
		let isValid = this.isValid(newValue);

		// Validate for Empty string and redundant value before adding
		if (newValue.length && !isExist) {
			let newListValues = A(this.listDataValues);
			newListValues.pushObject({ value: newValue, isValid });
			target.value = "";			// Nullifies the text box value in DOM
			this.onUpdate(newListValues);
		}
	}

	isValid(value) {
		if(this.validationConfig && this.validationConfig.validationRule) {
			return this.validationConfig.validationRule.test(value);
		}

		return true;
	}

	// Will delete the last value from the 'Value' array of model
	deleteRecentValue() {
		let lastValue = this.listDataValues[this.listDataValues.length - 1]
		if(lastValue && !lastValue.disable){
			let newListValues = A(this.listDataValues);
			newListValues.pop();
			this.onUpdate(newListValues);
		}
	}

	// Sets the Input text box width based on the available width from the parent
	setInputWidth(container, args) {
		let tag = args[0];
		let parentContainer = container;
		let thisComp = args[1];
		if(tag === 'span') {
			parentContainer = thisComp.element;
		} else {
			thisComp.element = container;
		}
		let inpElement = parentContainer && parentContainer.querySelector('input');
		if(inpElement) {
			let paddingOffset = 15;
			let inputStyle = window.getComputedStyle(inpElement);
			let minWidth = inputStyle.getPropertyValue('min-width');
			minWidth = +minWidth.replace('px', '');
			// Resetting the width of the input element
			inpElement.style.width = '0px';
			let inputOffsetLeft = inpElement.offsetLeft;
			if(!inputOffsetLeft){
				let inpElementContainer = parentContainer.querySelector('.fs-multiple-input-field');
				inputOffsetLeft = inpElementContainer.offsetLeft;
			}
			let remainingWidth = parentContainer.offsetWidth - Math.abs(inputOffsetLeft - parentContainer.offsetLeft);
			let calcWidth = remainingWidth - paddingOffset;
			if(calcWidth < minWidth){
				inpElement.style.width =  minWidth + 'px';
			} else {
				inpElement.style.width = remainingWidth - paddingOffset + 'px';
			}
		}
	}

	includes(value, list){
		list = list || this.listDataValues;
		return list.some((ele) => {
			return ele.value === value;
		})
	}


	remove(value){
		let newListValues = this.listDataValues.filter((ele) => {
			return ele.value === value ? false :true;
		});
		this.onUpdate(newListValues);
	}

	onUpdate(newListValues){
		if(this.args.onUpdate){
			// Update back only the values in an Array.
			let valueArr = newListValues.map((ele) => {
				return ele.value;
			})
			this.args.onUpdate(valueArr, newListValues);
		}
	}

	argsOnEdit(ele, index) {
		this.args.onEdit?.(ele, index);
	}

	@action
	onInputFocus(){
		this.isInputOnFocus = true;
	}

	// Checks for the separators in the Multivalued Input type
	@action
	updateValue(ev) {
		if (this.separators.indexOf(ev.key) >= 0) {
			ev.preventDefault();
			this.addValueToList(ev.target);
		}
		// Deleting the last value on pressing backspace on Empty textbox
		else if (ev.keyCode === keyStrokes.BACKSPACE && ev.target.value.length === 0) {
			this.deleteRecentValue();
		}
	}

	// Triggers on paste event only, adds multiple data
	@action
	bulkAddValues(ev) {
		let data = (ev.clipboardData || window.clipboardData).getData('text');

		//Verify if valid seperators are present
		let availableSeparators = this.separators.filter(s => data.indexOf(s) >= 0);
		if(!availableSeparators.length) {
			return;
		}

		let newValues = this.getValuesToAdd(data);

		if(newValues.length) {
			let newListValues = A(this.listDataValues);
			newValues.forEach(valueObj => {
				if(valueObj && !this.includes(valueObj.value, newListValues)) {
					newListValues.pushObject(valueObj)
				}
			});
			this.onUpdate(newListValues);

			// Stops pasting the clipboard data since the pills are already created
			ev.preventDefault();
		}
	}

	// Adds the text pill on blur
	@action
	addValue(ev) {
		this.addValueToList(ev.target);
		this.isInputOnFocus = false;
	}

	// Deletes the value from model and populate it in the textbox
	@action
	editValue(targetElement, index) {
		this.argsOnEdit(targetElement, index);
		if(this.args.editable && !targetElement.disable){
			let inpElement = this.element.getElementsByClassName('fs-multiple-option-input')[0];
			inpElement.value = targetElement.text || targetElement.value;
			this.remove(targetElement.value);
			inpElement.focus();
		}
	}

	// Delete the value from the model
	@action
	deleteValue(targetElement) {
		this.args.onDelete?.(...arguments);
		if(!targetElement.disable){
			this.remove(targetElement.value);
		}
	}

	@action
	onContainerFocusIn() {
		this.args.onContainerFocusIn?.(...arguments);
	}

	@action
	onContainerFocusOut(event) {
		if(event.relatedTarget && !this.element.contains(event.relatedTarget)) {
			this.args.onContainerFocusOut?.(...arguments);
		}
	}
}
