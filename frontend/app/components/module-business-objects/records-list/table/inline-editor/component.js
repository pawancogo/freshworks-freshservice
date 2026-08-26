import Component from '@ember/component';
import { computed } from '@ember/object';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import { inject as service } from '@ember/service';
import { get } from '@ember/object';

import { NUMBER_TYPE } from 'freshservice/constants/business-object-constants';

export default Component.extend({
	tagName: '',
	moment: service(),
	currentAccount: service(),
	dateTimeFormats: service(),

	getFieldName: computed('model.records.@each.id', function() {
		return this.getCellValue(this.value)
	}),

	isParagraphField: computed('model.records.@each.id', function() {
		return this.column.field_type && this.column.field_type == "PARAGRAPH";
	}),

	getCellValue: function(value) {
		let isNumberType = this.column.field_type === NUMBER_TYPE;
		if((!isNumberType && !value) || (isNumberType && typeof value != 'number')) {

			// Usually for all the records, we data from api like this 
			// {'text_field': 'Business Objects'}
			// But for a record for dependent field - we don't receive the data under the field's name
			// instead we receive it under the subfield's name eg - for dependent field 'cat_dep'
			// { cat_dep_1: '2', cat_dep_2: '4', cat_dep_3: '6'}
			if(this.column.fields && this.column.fields.length) {
				let displayStr = '', choices = {};
				this.flattenChoices(this.column.fieldChoices, choices);
				this.column.fields.forEach((field, index) => {
					if(index != 0 && choices[this.row.get(field.name)]) {
						displayStr += ' , ';
					}
					displayStr += (choices[this.row.get(field.name)] || '') + ' ';
				});
				return displayStr;		// Example result -- 'Hardware, Computer, Mac'
			} else {
				return '-';
			}
		} else if (typeof value == 'object') {		// Field type - lookup and location
			// If the record is an agent/requester lookup, we append email as well
			if(value["email"]) {
				return	value["value"] + ' - ' + value["email"];
			} else {
				return value["value"];
			}
		} 
		// Field type - Dropdown 
		else if(this.column.fieldChoices.length) {
			let choice = this.column.fieldChoices.find(choice => choice.id == value)
			return choice && (choice["value"]);
		} 
		// Field type - DATE 
		else if (this.column.field_type === "DATE") {
			let format = helpdeskDateFormats[get(this, 'currentAccount.dateFormat')];
			return get(this, 'moment').moment(this.value).format(format);
		}
		// Field type - DATE_TIME
		else if (this.column.field_type === 'DATE_TIME') {
			let format = this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt'];
			return get(this, 'moment').moment(this.value).format(format);
		}
		// Field type - Numeric, Text
		else {
			return value;
		}
	},

	flattenChoices: function(fieldChoices, choices) {
		fieldChoices.forEach(choice => {
			choices[choice.id] = choice.value;
			if(choice.nested_options) {
				this.flattenChoices(choice.nested_options, choices);
			}
		});
	}
});