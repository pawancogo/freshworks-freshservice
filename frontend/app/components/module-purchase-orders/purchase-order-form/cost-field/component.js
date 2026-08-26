import Component from '@glimmer/component';
import { computed, action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class CostFieldComponent extends Component {
    @tracked currentValue = '';

	constructor() {
        super(...arguments);
		this.currentValue = this.value;
    }

	@computed('args.{value,separator}')
	get value() {
		let value = (this.args.value !== undefined && this.args.value !== null) ?  this.args.value + '' : '';
		if (this.separator === ',' && value) {
			value = value.replace('.', ',');
		}

		if (!this.currentValue) {
			this.currentValue = value;
		}
		return value;
	}

	set value(value) {
		this.currentValue = value;
	}

    get separator() {
        return this.args.separator || '.';
    }

    @action
	changeEditable(event) {
        this.args.onChange(event.target.value.replace(this.separator, '.'));
	}

    @action
	onInputChange(event) {
		//Validate the input pattern to match dot as decimal separator. 
		let match = event.target.value.match(/^\d*(\.\d*)?$/);
		//Validate the input pattern to match comma  as decimal separator. 
		if (this.separator === ',') {
			match = event.target.value.match(/^\d*(,\d*)?$/)
		}
		if (match) {
			event.target.value = match[0];
		} else {
			//Set appropriate separator for previous value incase of invalid input
			event.target.value = this.currentValue.replace((this.separator === ',' ? '.' : ','),this.separator) || '';
		}

	}
}