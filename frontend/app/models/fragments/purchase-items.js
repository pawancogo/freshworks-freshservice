import DS from 'ember-data';
import Fragment from 'ember-data-model-fragments/fragment';
import { validator, buildValidations } from 'ember-cp-validations';
import poUtil from 'freshservice/utils/po-utils';
import { get, computed } from '@ember/object';
import { copy } from '@ember/object/internals';

const { attr } = DS;

const Validations = buildValidations({
	item_name: {
		validators: [
			validator('presence', true),
			validator('length', {
				min: 1,
				max: 255
			})
		]
	},
	description: {
		validators: [
			validator('length', {
				min: 0,
				max: 255
			})
		]
	},
	cost: {
		validators: [
			validator('presence', true),
			validator('number', {
				allowString:true,
				gte: 0,
			})
		]
	},
	quantity: {
		validators: [
			validator('presence', true),
			validator('number', {
				allowString:true,
				gt: 0,
			})
		]
	},
	currentReceived: {
		validators: [
			validator('received-items-count-validator')
		]
	},
	tax_percentage: {
		validators: [
			validator('presence', true),
			validator('number', {
				allowString:true,
				gte: 0,
			})
		]
	}
});

export default Fragment.extend(Validations, {
	_id: attr('number'),
	item_id: attr('number'),
	item_type: attr('number'),
	item_name: attr('string'),
	description: attr('string'),
	cost: attr('number'),
	quantity: attr('number'),
	received: attr('number'),
	pending: attr('number'),
	currentReceived: attr('number'),
	tax_percentage: attr('number'),
	total_cost: computed('cost', 'quantity', 'tax_percentage', function () {
		let cost = poUtil.parseValue(get(this, 'cost'));
		let quantity = poUtil.parseValue(get(this, 'quantity'));
		let taxPercentage = poUtil.parseValue(get(this, 'tax_percentage'));
		let netAmt = quantity * cost
		return poUtil.roundFloat((netAmt * taxPercentage / 100) + netAmt, 2);
	}),
	// Overriding the copy method of Fragemnet inorder to remove _id prop during clone po.
	// Clone is not necessary we can remove this copy method
	copy() {
		// Ref https://github.com/offirgolan/ember-data-copyable/issues/15
		// Inorder for Fragment to support copy.
		let type = this.constructor;
		let props = Object.create(null);
	
		// Loop over each attribute and copy individually to ensure nested fragments
		// are also copied
		type.eachAttribute(name => {
		  if(name !== '_id') {
			props[name] = copy(get(this, name));
		  }
		});
	
		let modelName = type.modelName || this._internalModel.modelName;
		return this.store.createFragment(modelName, props);
	}
})
