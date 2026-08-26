import Component from '@glimmer/component';

import { getOwner } from '@ember/application';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { pluralize } from 'ember-inflector';
import { isPresent } from '@ember/utils';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { jsonStringify, COLUMN_FIELD_NAMES } from 'freshservice/utils/common';
import BrowserUtils from 'freshservice/utils/browser-utils';
import camelize from 'freshservice/utils/snakecase-camelcase';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class ModuleItilCommonEmberTableComponentsRequesterCellComponent extends Component {
	isCardOpen = false;
	tooltipAttr = null;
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

	@service store;
	@service intl;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service router;

	@reads('currentUser.isRtl') isRtl;

	// Reason for not using `args.module`, is to comply with ember-table-component invocation (which passes module via options only)
	@reads('args.options.module') module;

	@tracked renderLazyElement = false;
	@tracked showTooltip = false;
	@tracked locationPath = null;

	modulePlural = pluralize(this.module);

	// Check for associated data in the model first, then fall back to peek only if not found
	get requester() {
		// adding try/catch as in acceptance test causing issues
		try {
			const columnMapping = {
				"created_by": { sourceField: "createdByDetails", sourceFieldId: "createdBy" },
				"initiator": { sourceField: "initiator", sourceFieldId: "" },
				"Assign_to_Agent": { sourceField: "responder", sourceFieldId: "" },
				"default_primary_contact": { sourceField: 'primaryContact', sourceFieldId: '' },
				"requested_for": { sourceField: 'requestedFor', sourceFieldId: 'requestedFor' },
				"default_requester": {
						sourceField: this.args.field || 'requester',
						sourceFieldId: this.args.fieldId || 'requesterId',
				}
			};

			const defaultMapping = this.isPrimaryContactColumn
				? 'default_primary_contact' : 'default_requester';

			const { sourceField, sourceFieldId } = columnMapping[this.args.column?.name] ||  columnMapping[defaultMapping];

			let reqData = this.args.row?.[sourceField] ||
				(this.args.row[sourceFieldId]
					? (this.store.peekRecord(sourceField, this.args.row[sourceFieldId]))
					: {}
				);

			// If requester is not a store object, camelizing the data
			return (this.args.isRawObject ? camelize(reqData) : reqData);
		} catch(e) {
			/* eslint-disable no-console */
			console.log(e);
		}

		return {};
	}

	get isRequesterObjEmpty() {
		return !Object.keys(this.requester).length;
	}

	get name() {
		return this.requester?.displayName || this.requester?.name;
	}

	get phoneNumber() {
		return this.requester?.phone || this.requester?.mobile;
	}

	get isUserAgent() {
		let sourceField = this.args.column?.name in COLUMN_FIELD_NAMES ? COLUMN_FIELD_NAMES[this.args.column.name] : (this.args.field || 'requester');

		return this.args.row?.[sourceField]?.is_agent;
	}

	get isPrimaryContactColumn() {
		return this.currentAccount.msp && this.args.column?.name === 'primary_contact';
	}

	get showViewMoreDetails() {
    return !this.currentAccount.msp && this.args.allowRequesterViewSlider;
  }
  
	@extendForMSP(EXTENSION_TYPE.PARENT)
	get requesterUrl() {
		return this.isPrimaryContactColumn ? null : `/users/${this.requester?.id}`;
	}

	get requesterQueryHash() {
		return jsonStringify([{
			"value": [{ "id": this.requester?.id, "name": this.requester?.name }],
			"condition": this.args.column?.name in COLUMN_FIELD_NAMES ? this.args.column.name : "requester_id",
			"operator": "is_in",
			"type": "default"
		}]);
	}

	get showRecentTicketsLink() {
		return !this.isUserAgent && !this.args.hideRecentTicketLink && !this.isPrimaryContactColumn;
	}

	constructor(){
		super(...arguments);

		this.moduleService = getOwner(this).lookup(`service:${this.modulePlural}`);
	}

	//addIndexToCell used to add zIndex while opening in fixed column of table
	addIndexToCell(cardAttribute) {
		const requesterCell = cardAttribute.target?.closest('td');
		const isFixedCell = requesterCell?.classList.contains('is-fixed-left');
		this.moduleService?.listDropdown?.actions?.close();

		if (isFixedCell) {
			requesterCell.style.zIndex = '4';

			//To prevent dropdown cutoff within table
			if (BrowserUtils.isCurrentBrowser('Firefox') || BrowserUtils.isCurrentBrowser('Safari')) {
				let tableElement = document.querySelector('.ember-table-overflow');
				tableElement.style.overflowX = 'hidden';
			}
		}
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get requesterLocationId() {
		return this.requester?.locationId;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	updateLocationPath(location) {
		this.locationPath = location.locationPath;
	}

	@(task(function* (cardAttribute) {
		this.locationPath = null;
		this.setTooltipAttribute(cardAttribute);

		if (isPresent(this.requesterLocationId)) {
			let location = this.store.peekRecord('location', this.requesterLocationId);

			if (location?.locationPath) {
				this.locationPath = location.locationPath;
			} else {
				yield this.store.findRecord('location', this.requesterLocationId)
					.then((location) => {
						this.updateLocationPath(location);
					})
					.catch(() => {
						this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
					});
			}
		}
	}).drop())
	fetchLocation;

	//resetIndexToCell used to remove zIndex while closing in fixed column of table
	@action
	resetIndexToCell(cardAttribute) {
		this.isCardOpen = false;
		this.tooltipAttr = null;

		const requesterCell = cardAttribute.target?.closest('td');
		const isFixedCell = requesterCell?.classList.contains('is-fixed-left');

		if (isFixedCell) {
			requesterCell.style.removeProperty('z-index');

			if (BrowserUtils.isCurrentBrowser('Firefox') || BrowserUtils.isCurrentBrowser('Safari')) {
				let isDropdownOpen = document.querySelector('.ember-table-overflow .ember-basic-dropdown-content');

				if(!isDropdownOpen) {
					let tableElement = document.querySelector('.ember-table-overflow');
					tableElement.style.removeProperty('overflow');
				}
			}
		}
	}

	@action
	setCardPosition(cardAttribute) {
		const mouseEvent = this.tooltipAttr?.triggerEvent;
		const horizontalDelta = 15;

		let trigger = cardAttribute.instance.reference;
		let content = cardAttribute.instance.popper;

		let { top, left, height, width } = trigger.getBoundingClientRect();
		left = mouseEvent ? mouseEvent.clientX + horizontalDelta : left;

		let contentPosition = content.getBoundingClientRect();
		let remainingBelowPosition = Math.abs(window.innerHeight - (top + height));
		let rightBoundary = left + contentPosition.width;

		if (left < 0) {
			left = horizontalDelta;
		}

		let style = {
			left: left,
			top: top + 24
		};

		if (remainingBelowPosition < contentPosition.height) {
			style.top = top - contentPosition.height - 10;
		}

		if (this.isRtl && left > contentPosition.width) {
			style.left = mouseEvent ? left - contentPosition.width - horizontalDelta * 2 : left + width - contentPosition.width;
		}

		if (rightBoundary > window.innerWidth) {
			let offset = mouseEvent ? contentPosition.width : rightBoundary - window.innerWidth;
			style.left = left - offset - horizontalDelta;
		}

		content.style.left = `${style.left}px`;
		content.style.top = `${style.top}px`;

		if (!this.isCardOpen) {
			this.isCardOpen = true;
			const focusedDiv = content.querySelector('.requester-focus-div');
			this.markCardFocus(focusedDiv);
			const btnWrapper = content.querySelector('.requester-details-text');
			this.addListenerToBtn(btnWrapper);
		}
	}

	@action
	setTooltipAttribute(cardAttribute) {
		this.tooltipAttr = cardAttribute
		this.addIndexToCell(cardAttribute);
	}

	//On focus-out event overriding default behaviour not to hide
	@action
	editTooltipEvent() {
		this.tooltipAttr && (this.tooltipAttr.isShown = false);
	}

	//Move the focus to card When card opens
	@action
	markCardFocus(focusedDiv) {
		if (focusedDiv) {
			focusedDiv.focus();
		}
	}

	// Adding Keydown listener to the copy button
	@action
	addListenerToBtn(btnWrapper) {
		if (btnWrapper) {
			let copyBtn = btnWrapper.querySelector('button');
			copyBtn && copyBtn.addEventListener('focusout', this.editTooltipEvent);
		}
	}

	//To Stop Row click
	preventRowClickEvent(event) {
		event?.stopPropagation();
	}

	// Handle keydown on the last button
	@action
	handleCardFocus(event) {
		if (event.target.className.includes('recent_tickets') &&
			(event.relatedTarget.className.includes('copy-btn') || event.relatedTarget.className.includes('request-name'))) {
			this.editTooltipEvent();
		}
	}

	@action
	closeCard() {
		this.showTooltip = false;
	}

	@action
	onAvatarUrlRefetch(updatedAvatarUrl) {
		if (this.requester && this.requester.avatarUrl !== updatedAvatarUrl) {
			this.requester.avatarUrl = updatedAvatarUrl; // update new avatarUrl to the model
		}
	}
}
