import Component from '@glimmer/component';
import { action, computed } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';

export default class WarrantyField extends Component {
	yearChoices = this.getChoices(11);
	monthChoices = this.getChoices(12);

	@tracked selectedYear = null;
	@tracked selectedMonth = null;

	@computed ('selectedYear', 'selectedMonth')
	get warranty() {
		let year = (this.selectedYear) ? this.selectedYear.value : 0;
		let month = (this.selectedMonth) ? this.selectedMonth.value: 0;

		return (year * 12) + month;
	}

	get model() {
		return this.args.object;
	}

	get formScope() {
		return this.args.fs;
	}

	get propertyName() {
		return this.args.propertyName;
	}

	getChoices(count) {
		return A([...Array(count).keys()].map((item, i) => {
			return {
				name: String(i),
				value: i
			}
		}));
	}

	constructor() {
		super(...arguments);

		let warranty = this.model.get(this.propertyName);

		if(warranty) {
			let year = parseInt(warranty/12);
			let month = (warranty%12);

			this.selectedYear = this.yearChoices.findBy('value', year);
			this.selectedMonth = this.monthChoices.findBy('value', month);
		}
	}

	@action
	onUpdateYear(value) {
		this.selectedYear = value;

		this.model.set(this.propertyName, this.warranty);
	}

	@action
	onUpdateMonth(value) {
		this.selectedMonth = value;

		this.model.set(this.propertyName, this.warranty);
	}
}
