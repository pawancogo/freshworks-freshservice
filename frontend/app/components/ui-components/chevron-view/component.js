import Component from '@glimmer/component';

import { run } from '@ember/runloop';
import { reads } from 'macro-decorators';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';

import { setEventListener } from 'freshservice/utils/dom-utils';

const ADJUSTED_MARGIN = 36;
const MAX_PILL_WIDTH = 202;
const NEGATIVE_MARGIN = 5;

export default class UiComponentsChevronViewComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service currentUser;
	@service moduleFields;
	@service flashMessages;

  popperOptions = {
		modifiers: {
			computeStyle: {
				enabled: false
			},
			applyStyle: {
				enabled: true,
				fn: (data) => {
					this.setTooltipPosition(data);
				}
			}
		}
	};

	@reads('currentUser.isRtl') isRtl;

	@tracked hideNavigation = true;
	@tracked rightDisabled = false;
	@tracked leftDisabled = false;

	get status() {
		let model = this.args.model;
		let currentStatus = model.status;

		if(model.hasDirtyAttributes) {
			let changedAttrs = model.changedAttributes();
			if('status' in changedAttrs) return changedAttrs['status'][0];
		}

		return currentStatus;
	}

	get chevron() {
		return document.querySelector('.chevron-list');
	}

	get chevronItems() {
		return document.querySelectorAll('.chevron-list li');	
	}

	get chevronInProgress() {
		return document.querySelector('.chevron-state.inprogress');
	}

	get chevronWrapper() {
		return document.querySelector('.ember-chevron');
	}

	get completedStages() {
		let index = Array.from(this.chevronItems).indexOf(this.chevronInProgress);
		return Array.from(this.chevronItems).slice(0, index);
	}

	constructor() {
		super(...arguments);
		setEventListener(window, 'resize', this.handleScroll);
		set(this.args.registeredCallbacks, 'handleScroll', this.handleScroll);
	}

	@action
	statusClasses(status, statusList, index) {
		let currentState = '';
		let baseClass = 'chevron-state';
		let isStart = index === 0 ? 'start' : '';
		let isEnd = index === statusList.length - 1 ? 'end' : '';

		if(this.args.model?.stateTraversal?.includes(status) && (status !== this.status)) {
			currentState = 'completed';
		} else if(status === this.status) {
			currentState = 'inprogress';
		} else {
			currentState = 'open';
		}

		return `${baseClass} ${currentState} ${isStart} ${isEnd}`.replace('  ', ' ').trim();
	}

  @action
	setTooltipPosition(tooltipAttr) {
		let trigger = tooltipAttr.instance.reference;
		let content = tooltipAttr.instance.popper;

		let { top, left } = trigger.getBoundingClientRect();

		content.style.left = `${left}px`;
		content.style.top = `${top - 50}px`;
	}

	@action
	handleNavigation(dir) {
		let wrapperWidth = this.chevronWrapper?.clientWidth;
		let chevronWidth = this.chevron?.clientWidth;

		if(this.chevron && wrapperWidth && chevronWidth && chevronWidth > wrapperWidth) {
			let minLeft = 0;
			let maxLeft = chevronWidth - wrapperWidth;

			let calculatedLeft = 0;
			// when scrolling right, the values will be negative and while scrolling left, the values will be positive
			let currentLeft = Math.abs(parseInt(this.chevron.style[this.isRtl ? 'right' : 'left'] || 0));
			// when we are navigating left/right we must not navigate full width but navigate n-1
			let scrollWidth = wrapperWidth - (MAX_PILL_WIDTH + ADJUSTED_MARGIN);

			if(dir === 'right') {
				this.leftDisabled = false;

				// close to the end
				if(currentLeft >= maxLeft) {
					this.rightDisabled = true;
					calculatedLeft = -maxLeft - ADJUSTED_MARGIN;
				} else {
					calculatedLeft = -currentLeft - scrollWidth;
					// check if close to the end
					if(Math.abs(calculatedLeft) >= maxLeft) {
						this.rightDisabled = true;
						calculatedLeft = -maxLeft - ADJUSTED_MARGIN;
					}
				}
			} else if(dir === 'left') {
				this.rightDisabled = false;

				if(currentLeft <= minLeft) {
					this.leftDisabled = true;
					calculatedLeft = minLeft;
				} else {
					calculatedLeft = -currentLeft + scrollWidth;
					// check if close to the start
					if(calculatedLeft >= minLeft) {
						this.leftDisabled = true;
						calculatedLeft = minLeft;
					}
				}
			}

			this.chevron.style[this.isRtl ? 'right' : 'left'] = `${calculatedLeft}px`;
		}
	}

	@action
	handleScroll() {
		this.hideNavigation = true;
		this.leftDisabled = false;
		this.rightDisabled = false;

		run.later(() => {
			let wrapperWidth = this.chevronWrapper?.clientWidth;
			let chevronWidth = this.chevron?.clientWidth;

			let minLeft = 0;
			let calculatedLeft = 0;
			// css left property that can be set on the chevron, so that the extreme right of the chevron is visible
			let maxLeft = chevronWidth - wrapperWidth;

			if(chevronWidth > wrapperWidth) {
				// calculate width of completed pills
				this.completedStages.forEach(x => { calculatedLeft += (x.clientWidth - NEGATIVE_MARGIN) });

				if(calculatedLeft >= maxLeft) {
					// reached max end - size of list
					calculatedLeft = -maxLeft - ADJUSTED_MARGIN;
					this.leftDisabled = false;
					this.rightDisabled = true;
				} else if(calculatedLeft <= minLeft) {
					// reached max start - 0
					calculatedLeft = minLeft;
					this.leftDisabled = true;
					this.rightDisabled = false;
				} else if((calculatedLeft + MAX_PILL_WIDTH) > wrapperWidth) {
					// reached end [only small scrollable area left, so we can scroll to end]
					calculatedLeft = -calculatedLeft;
				} else {
					// reached start [only small scrollable area left, so we can scroll to start]
					calculatedLeft = minLeft;
				}

				calculatedLeft = `${calculatedLeft}px`;
			} else {
				calculatedLeft = `0px`;
			}

			if(this.chevron) {
				this.hideNavigation = this.chevron?.clientWidth <= this.chevronWrapper?.clientWidth;
				this.chevron.style[this.isRtl ? 'right' : 'left'] = calculatedLeft;
			}
		}, 500);
	}

	@action
	chevronInserted(el, [statusList, index]) {
		if((statusList.length - 1) === index) {
			this.handleScroll();
		}
	}
}
