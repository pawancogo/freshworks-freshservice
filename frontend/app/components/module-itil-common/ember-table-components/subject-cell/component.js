import Component from '@glimmer/component';

import { getOwner } from '@ember/application';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { isPresent } from '@ember/utils';
import { task } from 'ember-concurrency';
import { pluralize } from 'ember-inflector';
import { action, computed } from '@ember/object';
import { inject as service } from '@ember/service';

import TimeUtil from 'freshservice/utils/time-util';
import BrowserUtils from 'freshservice/utils/browser-utils';
import { navigateToModuleDetails, MODULE_URLS, getTPCRFeatureNameBasedOnModule, getShowPageRoute } from 'freshservice/utils/common';

import keyStrokes from 'freshservice/constants/keyboard-code-enums';

const MODULES_WITH_AUTO_REFRESH = ['ticket', 'change'];
const NOTE_SUPPORTED_MODULES = ['ticket'];

export default class ModuleItilCommonEmberTableComponentsSubjectCellComponent extends Component {
	isDataLoaded = false;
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

	@service intl;
	@service store;
	@service router;
	@service moment;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service dateTimeFormats;
	@service router;

	@reads('args.ignoreFooter') ignoreFooter;
	@reads('args.moduleLocation') moduleLocation;
	@reads('args.row.constructor.modelName') module; // ex: ticket (singular)
	@reads('args.row.archived') isEntityArchived;
	@reads('currentUser.preferences.shortcuts_enabled') isKeyboardShortcutsEnabled;
	@reads('currentUser.isRtl') isRtl;

	@tracked bodyText = "";
	@tracked noteType = "";
	@tracked createdAt = this.args.row.createdAt;
	@tracked requester = this.args.row.requester;
	@tracked requesterAvatarUrl = this.requester?.avatarUrl;
	@tracked showTooltip = false;

	translatedModule = this.intl.t(`fs.modules.${this.module}`);

	get textSuffix() {
		return this.moduleLocation === 'recentTickets' ? '' : `#${this.args.row.humanDisplayId}`;
	}

	get relativeDateFromCreated() {
		return TimeUtil.getRelativeDateFromNow(this.createdAt, this.moment);
	}

	get createdTime() {
		let sameYear = TimeUtil.isCurrentYear(this.createdAt, this.moment);
		let formatName = sameYear ? 'dateTimeWithoutYearAt' : 'fullDateTimeAt';
		let format = this.dateTimeFormats.getFormat[formatName];

		return TimeUtil.formatDate(this.createdAt, format, this.moment);
	}

	@computed('currentUser.preferences.@each')
	get isCompactView() {
		return this.module && this.currentUser.preferences[`${this.module}_ui_preference`] === "compact";
	}

	get subjectLink() {
		const getSubjectLinkInfo = (feature='', href='', route='', checkForTempFeature=false, checkIfAgentHasBetaFeature=false, userPrefKey='') => (
			{ feature, href, route, checkForTempFeature, checkIfAgentHasBetaFeature, userPrefKey }
		);

		let mod, modPlural, feature, href, route, checkTempFeature, checkBeta;

		mod = this.args.options.module;

		if (this.moduleLocation === 'recentTickets') {
			mod = 'ticket';
		} 
		
		if (mod) { // module is a mandatory param to construct other values
			modPlural = pluralize(mod);
			feature = getTPCRFeatureNameBasedOnModule(mod);
			href = '/' + MODULE_URLS[modPlural];
			route = getShowPageRoute(modPlural);
			checkTempFeature = false;
			checkBeta = true;

			return getSubjectLinkInfo(feature, href, route, checkTempFeature, checkBeta);
		}

		return getSubjectLinkInfo();
	}

	get noDescriptionText() {
		return this.args?.options?.module === 'ticket'
			? this.intl.t('fs.tickets.no_description') //TODO: [FS-132789] this can be removed once translations for problem is done 'fs.tcpr_common.no_description'
			: this.intl.t(`fs.${this.module}s.no_description`);
	}

	// Auto refresh icon ?
	get isAutoRefreshSupportedModule() {
		return MODULES_WITH_AUTO_REFRESH.includes(this.args?.options?.module);
	}

	// Reply ?
	get isReplySupported() {
		const MODULE_TO_REPLY_PRIV = {
			'ticket': this.currentUser.hasScopedAbilities(['reply_ticket'], this.args.row)
		};
		return MODULE_TO_REPLY_PRIV[this.args?.options?.module];
	}

	// Add Note && latest note fetch?
	get isNoteSupported() {
		return NOTE_SUPPORTED_MODULES.includes(this.args?.options?.module);
	}

	get hideFooter() {
		return isPresent(this.ignoreFooter) ? this.ignoreFooter : !(this.isReplySupported || this.isNoteSupported);
	}

	get skipLatestNoteFetch() {
		return !this.isNoteSupported || (this.moduleLocation === 'recentTickets');
	}

	constructor() {
		super(...arguments);
		
		this.moduleService = getOwner(this).lookup(`service:${pluralize(this.args?.options?.module)}`);
	}

	@(task(function* (cardAttribute) {
		this.setTooltipAttribute(cardAttribute);
		this.addIndexToCell(cardAttribute);

		if(!this.isDataLoaded) {
			if (!this.skipLatestNoteFetch) {
				yield this.args.row?.latestNote?.() // Get latest note and render in the hover card
					.then(this.handleLatestNote)
					.catch(() => {
						this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
					});
			}
			else {
				this.handleLatestNote(); // AddNote not supported, render only description in the hover card
			}
		}
	}).drop())
	fetchLatestNote;

	@action
	hideCard() {
		this.triggerEvent = null;
		this.showTooltip = false;
	}

	@action
	showCard(e = null) {
		if(e) this.triggerEvent = e;
		this.showTooltip = true;
	}

	@action
	handleMouseHover(e) {
		if(e.type === 'mouseenter') {
			// hide all hover card before showing next hover card, prevent multiple hover card from getting shown
			document.querySelectorAll('tr .handle-subject-hover-card').forEach(el => {
				if(e.target !== el.parentElement && e.target.querySelector('.subject-card-content')?.classList?.contains('ember-tooltip-show')) {
					el.dispatchEvent(new Event('focusout'));
				}
			});
			this.showCard(e);
		}

		if(e.type === 'mouseleave') {
			this.hideCard();
		}
	}

	// keydown is added for ally
	@action
	handleKeyboard(e) {
		if(e.target.classList.contains('subject-cell') && e.which === keyStrokes.SPACE && !this.isKeyboardShortcutsEnabled) {
			e.preventDefault();
			this.showCard();
		}

		if(e.which === keyStrokes.ESCAPE) {
			if(!this.isKeyboardShortcutsEnabled) {
				let el = this.tooltipAttr?.target;
				el?.focus();
			}
			this.hideCard();
		}
	}

	@action
	handleFocusForShortcuts(e) {
		// focusin & focusout are added for keyboard shortcuts
		if(!e.target.classList.contains('subject-cell') && e.type === 'focusin') {
			this.showCard(e);
		}

		if(!e.target.closest('.quick-reply-note') && e.type === 'focusout') {
			this.hideCard(e);
		}
	}

	@action
	handleFocus(el) {
		// focus only if keyboard shortcut is not enabled
		if(this.triggerEvent?.type !== 'mouseenter' && !this.isKeyboardShortcutsEnabled) {
			el?.querySelector('.quick-reply-note .reply_btn')?.focus();
		}
	}

	@action
	handleFocusTrap(e) {
		let quickActions = e.target.closest('.quick-reply-note');
		if(e.target.classList.contains('focus-indicator-top')) {
			return quickActions.querySelector('.quick-reply-note .note_btn').focus();
		}

		if(e.target.classList.contains('focus-indicator-bottom')) {
			return quickActions.querySelector('.quick-reply-note .reply_btn').focus();
		}
	}

	//addIndexToCell used to add zIndex while opening in fixed column of table
	@action
	addIndexToCell(cardAttribute) {
		const subjectCell = cardAttribute.target?.closest('td');
		const isFixedCell = subjectCell?.classList.contains('is-fixed-left');

		this.moduleService?.listDropdown?.actions?.close();
		this.moduleService.subjectCellCardComponentRef = this;

		if (isFixedCell) {
			subjectCell.style.zIndex = '4';
				//To prevent dropdown cutoff within table
			if (BrowserUtils.isCurrentBrowser('Firefox') || BrowserUtils.isCurrentBrowser('Safari')) {
				let tableElement = document.querySelector('.ember-table-overflow');
				tableElement.style.overflowX = 'hidden';
			}
		}
	}

	//resetIndexToCell used to remove zIndex while closing in fixed column of table
	@action
	resetIndexToCell(cardAttribute) {
		this.tooltipAttr = null;
		this.isDataLoaded = false;
		const subjectCell = cardAttribute.target?.closest('td');
		const isFixedCell = subjectCell?.classList.contains('is-fixed-left');
		this.moduleService.subjectCellCardComponentRef = null;

		if (isFixedCell) {
			subjectCell.style.removeProperty('z-index');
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
		const mouseEvent = this.triggerEvent;
		const horizontalDelta = 15;

		let trigger = cardAttribute.instance.reference;
		let content = cardAttribute.instance.popper;
		let contentMaxHeight = 220;
		if(this.skipLatestNoteFetch && trigger?.parentNode) { //overriding the default content max height if the card is not dependent on latest note fetch(-> static max height based on desc alone)
			contentMaxHeight = trigger.parentNode.querySelector('.subject-card-content').getBoundingClientRect().height;
		}

		let { top, left, height, width } = trigger.getBoundingClientRect();
		left = mouseEvent ? mouseEvent.clientX + horizontalDelta : left;

		let contentPosition = content.getBoundingClientRect();
		let remainingBelowPosition = Math.abs(window.innerHeight - (top + document.querySelector('.subject-card-wrapper')?.offsetHeight || height));
		let rightBoundary = left + contentPosition.width;

		if (left < 0) {
			left = horizontalDelta;
		}

		let style = { left: left, top: top + 24 };

		if (remainingBelowPosition < contentMaxHeight) {
			style.top = top - contentMaxHeight - 10;
		}

		if (this.isRtl && left > contentPosition.width) {
			style.left = mouseEvent ? left - contentPosition.width - horizontalDelta * 2 : left + width - contentPosition.width;
		}

		if (rightBoundary > window.innerWidth) {
			let offset = mouseEvent ? contentPosition.width : rightBoundary - window.innerWidth;
			style.left = left - offset - horizontalDelta;
		}

		content.style.left = (this.moduleLocation === 'recentTickets') ? 'auto' : `${style.left}px`;
		content.style.top = `${style.top}px`;
	}

	@action
	setSubjectData(fetchedObj, isNote) {
		if (isNote) {
			this.bodyText = fetchedObj.bodyText;
			this.createdAt = fetchedObj.createdAt;
			this.requester = fetchedObj.user;
			this.requesterAvatarUrl = fetchedObj.user.avatar_url;
			if (fetchedObj.noteType.includes('note')) {
				this.noteType = this.intl.t(`fs.tickets.subject_cell.note`)
			} else {
				this.noteType = this.intl.t(`fs.tickets.subject_cell.${fetchedObj.noteType}`)
			}
		} else {
			this.bodyText = fetchedObj.descriptionText;
			this.createdAt = fetchedObj.createdAt;
			this.requester = fetchedObj.requester;
			this.requesterAvatarUrl = this.requester?.avatarUrl;
			this.noteType = this.intl.t('fs.tickets.subject_cell.reported')
		}
		this.isDataLoaded = true;
	}

	@action
	handleLatestNote(record) {
		record && this.store.pushPayload(record);
		if (isPresent(record?.conversation)) {
			this.setSubjectData(this.args.row.lastConversation, true);
		} else {
			this.setSubjectData(this.args.row, false);
		}
	}

	@action
	setTooltipAttribute(cardAttribute) {
		this.tooltipAttr = cardAttribute
	}

	@action
	navigateToDetailsPage(module, entity, urlHashParam, event) {
		const openInNewTab = event?.ctrlKey || event?.metaKey;

		navigateToModuleDetails({ module, entity, urlHashParam, openInNewTab, isEmberDetailsEnabled: true, router: this.router });
	}
}
