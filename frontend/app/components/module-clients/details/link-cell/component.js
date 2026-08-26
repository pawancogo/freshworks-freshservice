import Component from '@glimmer/component';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { CLIENT_RELATED_MODULES } from 'freshservice/constants/clients/details';
import { inject as service } from '@ember/service';

export default class ModuleItilCommonEmberTableComponentsLinkCellComponent extends Component {
	@service currentUser;
	@reads('args.options.config.clientModel') clientModel;
	@reads('args.options.module') module;
	@reads('currentUser.isRtl') isRtl;
	showLinkPopover = this.module === CLIENT_RELATED_MODULES.location;
	popperOptions = {
		modifiers: {
			computeStyle: {
				enabled: false
			},
			applyStyle: {
				enabled: true,
				fn: (data) => {
					this.setCardPosition(data);
				}
			}
		}
	};

	get isPrimary() {
		if (this.module === CLIENT_RELATED_MODULES.location) {
			return this.clientModel?.primaryLocationId == this.args.row.id;
		}
		return false;
	}

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	get linkCellClass() {
		let cssClasses = !this.isModernUI ? 'btn-link cell-link ellipsis p10' : 'cell-link ellipsis';
		if (this.isPrimary) {
			cssClasses += ' is-primary';
		}
		return cssClasses;
	}

	@action
	resetEventTarget() {
		this.tooltipAttr = null;
	}

	@action
	cacheEventTarget(cardAttribute) {
		this.tooltipAttr = cardAttribute;
	}

	@action
	setCardPosition(cardAttribute) {
		const mouseEvent = this.tooltipAttr?.triggerEvent;
		// By the time this function is called, the mouseEvent is already null
		if (!mouseEvent) {
			return false;
		}
		const deltaDistance = 15;

		let content = cardAttribute.instance.popper;
		let contentRects = content.getBoundingClientRect();

		// Calculate the horizontal position
		let left = 'auto';
		let right = 'auto';

		if (this.isRtl) {
			
			// for RTL, show the popover to the left
			right = window.innerWidth - mouseEvent.clientX + deltaDistance;

			// If goes out of bounds, align it to the left edge
			if (right + contentRects.width > window.innerWidth) {
				left = deltaDistance;
				right = 'auto';
			}
		} else {
			// for LTR, show the popover to the right
			left = mouseEvent.clientX + deltaDistance;

			// If goes out of bounds, align it to the right edge
			if (left + contentRects.width > window.innerWidth) {
				right = deltaDistance;
				left = 'auto';
			}
		}

		content.style.left = left === 'auto' ? 'auto' : `${left}px`;
		content.style.right = right === 'auto' ? 'auto' : `${right}px`;

		// Calculate the vertical position. Position it below the trigger element
		// If bottom edge of the popover goes out of bounds, align it to the top edge of the trigger element
		let trigger = cardAttribute.instance.reference;
		let triggerRects = trigger.getBoundingClientRect();

		let top = triggerRects.y + triggerRects.height;

		// If goes out of bounds, align it to the bottom edge
		if (top + contentRects.height > window.innerHeight) {
			top = triggerRects.y - contentRects.height;
		}

		content.style.top = `${top}px`;
	}
}
