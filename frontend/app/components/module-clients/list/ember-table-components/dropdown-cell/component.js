import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class DropdownCellComponent extends Component {
	@service store;

	get column() {
		return this.args.column;
	}

	get customFieldName() {
		return this.column?.name;
	}

	get value() {
		return this.args.value;
	}

	get dropdownValue() {
		const record = this.store
			.peekAll('workspace-form-field')
			.findBy('name', this.customFieldName);

		if (record) {
			const choice = record.choices?.findBy('id', this.value);
			return choice ? choice.value : null;
		}
		return null;
	}
}
