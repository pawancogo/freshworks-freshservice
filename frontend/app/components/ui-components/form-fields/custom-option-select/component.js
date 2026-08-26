import Component from '@glimmer/component';
import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';
import { get } from '@ember/object';

export default class CustomOptionSelectComponent extends Component {
	constructor() {
		super(...arguments);
		this.validateCustomOptionSelectFieldArgs();
	}
	validateCustomOptionSelectFieldArgs() {
		const requiredProperties = [
			'schema.optionValuePath',
			'schema.optionLabelPath',
			'schema.propertyName',
			'model',
			'schema.fieldOptions.customOptionComponent',
		];

		requiredProperties.forEach((propertyPath) => {
			assert(
				`${propertyPath} is required for custom option select component`,
				isPresent(get(this.args, propertyPath))
			);
		});
	}
}
