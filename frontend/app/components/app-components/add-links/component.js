import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { schedule } from '@ember/runloop';

export default class AppComponentsAddLinksComponent extends Component {
	@service store;

	@reads('args.model') model;
	@reads('args.propertyName') propertyName;
	@reads('args.schema.fieldOptions') fieldOptions;
	@reads('args.schema.name') fieldName;
	@reads('args.schema.fieldOptions.maxLinks') maxLinks;

	@tracked links;

	constructor() {
		super(...arguments);
		this.links = this.model.get(this.propertyName);
		if(!this.links.length && this.fieldOptions.showEmptyLinkField) {
			this.links.pushObject(this.store.createFragment('fragments/link'));
		}
	}

	get isAddDisabled() {
		return this.maxLinks && this.links.length >= this.maxLinks;
	}

	focusOnFirstInputField(fieldIndex) {
		let inputSelectorRef = 'input';
		if(this.fieldOptions.linkOptions) {
			inputSelectorRef = '.ember-power-select-trigger';
		}
		const startInput = document.querySelector(`.${this.fieldName}-field .links-row:nth-child(${fieldIndex + 1}) .link-input-field ${inputSelectorRef}`);
		startInput?.focus();
	}

	/**
	 * Adds a new link
	 */
	@action
	addLink() {
		this.links.pushObject(this.store.createFragment('fragments/link'));
		schedule('afterRender', () => {
			this.focusOnFirstInputField(this.links.length - 1);
		});
	}

	/**
	 * deletes link
	 */
	@action
	deleteLink(link) {
		this.links.removeObject(link);
	}
}
