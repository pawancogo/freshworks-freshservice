import Component from '@glimmer/component';
import { action } from "@ember/object";
import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';
import { reads } from 'macro-decorators';

/**
 * @param model<EmberObject>
 * @param propertyName<string>
 * @param label<string>
 * @param description<string> - optional
 */
export default class SwitchWithDescription extends Component {
	@reads('args.model') model;
	@reads('args.propertyName') propertyName;
	@reads('args.label') label;
	@reads('args.fieldOptions.onToggle') onToggle;

	constructor() {
		super(...arguments);
		this.assertParams();
	}

	get value() {
		return this.model.get(this.propertyName);
	}

	get additionalWrapperClasses() {
		if (this.args.fieldOptions?.type === 'no-card') {
			return 'switch-with-description-wrapper-no-card';
		}
		return '';
	}

	assertParams() {
		assert(
			'model is required to run few actions',
			isPresent(this.args.model)
		);

		assert(
			'label is required to show the title',
			isPresent(this.label)
		);

		assert(
			'propertyName is required to get the value of the switch',
			isPresent(this.args.propertyName)
		);
	}

	@action
	updateSwitch(value) {
		if(this.onToggle) {
			this.onToggle(this.model, this.propertyName, value);
		} else {
			this.model.set(this.propertyName, value);
		}
	}
}
