import Component from '@glimmer/component';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { schedule } from '@ember/runloop';

/**
 * @description This component is used to add ip ranges
 * @param ipRanges<Array<ip-ranges>>
 * @param ipLimit<Number | undefined> optional
 * @param disableAddTooltip<string | undefined> optional
 */
export default class AppComponentsIPRangesComponent extends Component {
	@service store;

	@reads('args.ipRanges') ipRanges;
	@reads('args.ipLimit') ipLimit;

	constructor() {
		super(...arguments);
		if(!this.ipRanges.length) {
			this.ipRanges.pushObject(this.store.createFragment('fragments/ip-range'));
		}
	}

	get isAddDisabled() {
		return this.ipLimit && this.ipRanges.length >= this.ipLimit;
	}

	get isDeleteDisabled() {
		return this.ipRanges.length === 1;
	}

	focusOnIPRangeStartField(fieldIndex) {
		const startInput = document.querySelector(`.ip-ranges-row-wrapper:nth-child(${fieldIndex + 1}) .ip-range-start input`);
		startInput && startInput.focus();
	}

	/**
	 * Adds ip range
	 */
	@action
	addIPRange() {
		this.ipRanges.pushObject(this.store.createFragment('fragments/ip-range'));
		schedule('afterRender', () => {
			this.focusOnIPRangeStartField(this.ipRanges.length - 1);
		});
	}

	/**
	 * deletes ip range
	 */
	@action
	deleteIPRange(ipRange) {
		this.ipRanges.removeObject(ipRange);
	}
}
