import Component from '@glimmer/component';
import { getOwner } from '@ember/application';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';
import { pluralize } from 'ember-inflector';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

import BrowserUtils from 'freshservice/utils/browser-utils';

export default class CardOnHoverCellComponent extends Component {
	isDataLoaded = false;
	popperOptions = {
		modifiers: {
			computeStyle: {
				enabled: false,
			},
			applyStyle: {
				enabled: true,
				fn: (data) => {
					this.setCardPosition(data);
				},
			},
		},
	};

	@service intl;
	@service currentUser;
	@service flashMessages;

	@reads('args.row.constructor.modelName') module; // ex: ticket (singular)
	@reads('currentUser.isRtl') isRtl;

	@tracked showTooltip = false;

	constructor() {
		super(...arguments);

		this.tableService = getOwner(this).lookup(
			`service:${pluralize(this.args?.options?.module)}`
		);
	}

	@(task(function* (cardAttribute) {
		this.addIndexToCell(cardAttribute);

		if (!this.isDataLoaded) {
			try {
				yield this.args.fetchCardContent?.perform();
				this.isDataLoaded = true; // Set only if the task was successful
			} catch (error) {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			}
		}
	}).drop())
	getCardContent;

	@action
	hideCard() {
		this.triggerEvent = null;
		this.showTooltip = false;
	}

	@action
	showCard(e = null) {
		if (e) this.triggerEvent = e;
		this.showTooltip = true;
	}

	@action
	handleMouseHover(e) {
		if (e.type === 'mouseenter') {
			// hide all hover card before showing next hover card, prevent multiple hover card from getting shown
			document.querySelectorAll('tr .handle-hover-card').forEach((el) => {
				if (
					e.target !== el.parentElement &&
					e.target
						.querySelector('.card-on-hover-cell-content')
						?.classList?.contains('ember-tooltip-show')
				) {
					el.dispatchEvent(new Event('focusout'));
				}
			});
			this.showCard(e);
		}

		if (e.type === 'mouseleave') {
			this.hideCard();
		}
	}

	@action
	handleFocusForShortcuts(e) {
		// focusin & focusout are added for keyboard shortcuts
		if (!e.target.classList.contains('card-on-hover-cell') && e.type === 'focusin') {
			this.showCard(e);
		}
		if (e.type === 'focusout') {
			this.hideCard();
		}
	}

	//addIndexToCell used to add zIndex while opening in fixed column of table
	@action
	addIndexToCell(cardAttribute) {
		const cardCell = cardAttribute.target?.closest('td');
		const isFixedCell = cardCell?.classList.contains('is-fixed-left');

		this.tableService?.listDropdown?.actions?.close();
		this.tableService.hoverCellCardComponentRef = this;

		if (isFixedCell) {
			cardCell.style.zIndex = '4';
			//To prevent dropdown cutoff within table
			if (
				BrowserUtils.isCurrentBrowser('Firefox') ||
				BrowserUtils.isCurrentBrowser('Safari')
			) {
				let tableElement = document.querySelector('.ember-table-overflow');
				tableElement.style.overflowX = 'hidden';
			}
		}
	}

	//resetIndexToCell used to remove zIndex while closing in fixed column of table
	@action
	resetIndexToCell(cardAttribute) {
		this.isDataLoaded = false;
		const cardCell = cardAttribute.target?.closest('td');
		const isFixedCell = cardCell?.classList.contains('is-fixed-left');
		this.tableService.hoverCellCardComponentRef = null;

		if (isFixedCell) {
			cardCell.style.removeProperty('z-index');
			if (
				BrowserUtils.isCurrentBrowser('Firefox') ||
				BrowserUtils.isCurrentBrowser('Safari')
			) {
				let isDropdownOpen = document.querySelector(
					'.ember-table-overflow .ember-basic-dropdown-content'
				);
				if (!isDropdownOpen) {
					let tableElement = document.querySelector('.ember-table-overflow');
					tableElement.style.removeProperty('overflow');
				}
			}
		}
	}

	@action
	setCardPosition(cardAttribute) {
		const mouseEvent = this.triggerEvent;
		const horizontalDelta = 15;

		let trigger = cardAttribute.instance.reference;
		let content = cardAttribute.instance.popper;
		let contentMaxHeight = 220;
		if (trigger?.parentNode) {
			contentMaxHeight = trigger.parentNode
				.querySelector('.card-on-hover-cell-content')
				.getBoundingClientRect().height;
		}

		let { top, left, height, width } = trigger.getBoundingClientRect();
		left = mouseEvent ? mouseEvent.clientX + horizontalDelta : left;

		let contentPosition = content.getBoundingClientRect();
		let remainingBelowPosition = Math.abs(
			window.innerHeight -
				(top + document.querySelector('.card-on-hover-cell-wrapper')?.offsetHeight ||
					height)
		);
		let rightBoundary = left + contentPosition.width;

		if (left < 0) {
			left = horizontalDelta;
		}

		let style = { left: left, top: top + 24 };

		if (remainingBelowPosition < contentMaxHeight) {
			style.top = top - contentMaxHeight - 10;
		}

		if (this.isRtl && left > contentPosition.width) {
			style.left = mouseEvent
				? left - contentPosition.width - horizontalDelta * 2
				: left + width - contentPosition.width;
		}

		if (rightBoundary > window.innerWidth) {
			let offset = mouseEvent
				? contentPosition.width
				: rightBoundary - window.innerWidth;
			style.left = left - offset - horizontalDelta;
		}

		content.style.left = `${style.left}px`;
		content.style.top = `${style.top}px`;
	}
}
