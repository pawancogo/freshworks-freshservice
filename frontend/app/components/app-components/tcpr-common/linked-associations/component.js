import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { isPresent } from '@ember/utils';
import { assert } from '@ember/debug';
import { reads } from 'macro-decorators';
import {LINKED_ASSOCIATIONS} from 'freshservice/constants/common/freddy-suggestions/suggestions'

/**
 * Linked Associations Component
 * 
 * This component is used to render the linked associations Tcpr list
 * for the given parent module.
 */
export default class AppComponentsLinkedAssociationsComponent extends Component {
	@tracked defaultTabPosition;

	@reads('args.model') model;

	@service intl;

	get modelName() {
		return this.model.constructor.modelName;
	}

	get linkedAssociationsConfig() {
		return LINKED_ASSOCIATIONS[this.modelName];
	}

	get tabs() {
		return this.args.modules?.reduce((tabs, module) => {
			const count = this.model[this.linkedAssociationsConfig[module].countKey];
			if(count) {
				tabs.push({
					...this.linkedAssociationsConfig[module],
					count
				});
			}
			return tabs;
		}, []);
	}

	constructor() {
		super(...arguments);
		// Assert mandatory params
		assert(
			'parent model is required',
			isPresent(this.model)
		);
		assert(
			'associated modules parameter is required',
			isPresent(this.args.modules)
		);
		this.defaultTabPosition = this.tabs.findIndex(t => t.name === this.args.defaultTab) || this.tabs?.[0]?.name;
	}

	/**
	 * Will close the side modal
	 */
	@action
	onClose() {
		this.args.toggleModal?.(false);
	}
}
