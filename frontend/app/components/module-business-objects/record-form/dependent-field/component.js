import Component from '@ember/component';
import { set, setProperties } from '@ember/object';
import {inject as service} from '@ember/service';
import { A } from '@ember/array';
import constructNestedFieldService from 'freshservice/utils/construct-nested-field-choices';


export default Component.extend({
	fetch: service(),
	intl:service(),
	nestedObj: null,

	fOptions: { 'dependent': true },

	init() {
		this._super(...arguments);
		this.constructNestedObj();
	},

	constructNestedObj: function() {
		let level1 = [], level2 = [], level3 = [], titles = [], list = {};

		list = constructNestedFieldService.constructNestedFieldChoices(this.field.choices, {level1, level2, level3});
		
		const arr = [...list.level1, ...list.level2, ...list.level3];

		this.field.fields.forEach((field,index) => {
			titles.push(field.name);
			if(index === 0) {
				this.field['value'] = arr.find(item => item.id == this.field[field.name]);
			} else {
				this.field[field.name] = arr.find(item => item.id == this.field[field.name]);
			}
		})

		const options = {
			'level1': [titles[0], A(list.level1)],
			'level2': [titles[1], A(list.level2)],
			'level3': [titles[2], A(list.level3)]
		}
		// Construct an object which is compatible to be given as input to Nested Field(Dependent Select) Component 
		
		set(this, 'nestedObj', constructNestedFieldService.constructNestedFieldComponentInput(options, this.field));
	},

	actions: {
		updateLookup: function(field, attr, obj) {
			setProperties(field, {
				[attr]: obj,
				'errors': ''
			})
			return obj;
		}
	}
});
