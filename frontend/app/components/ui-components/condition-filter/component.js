import Component from '@glimmer/component';
import { ALL_OR_ANY_OPTIONS } from 'freshservice/constants/ui-components/condition-filter';
import { inject as service } from '@ember/service';
import  EmberObject, { action } from '@ember/object';
import { A } from '@ember/array';


export default class ConditionFilterComponent extends Component {
	allOrAnyOpts = ALL_OR_ANY_OPTIONS;
	@service intl;

	constructor() {
		super(...arguments);
	}

	get fields() {
		return this.args.object?.fields || A([]);
	}

	@action
	handleKeyEvents(event) {
		if (this.args.isDisabled) {
			event.preventDefault();
			event.stopPropagation();
		}
	}

	@action
	onDeleteCondition(index) {
		this.fields.removeAt(index);
	}

	@action
	onAddCondition() {
		this.fields.pushObject(EmberObject.create());
	}

	@action
	onFieldUpdate(field, index) {
		this.fields.replace(index, 1, [EmberObject.create(field)]);
	}
}
