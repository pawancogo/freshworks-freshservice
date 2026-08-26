import Component from '@ember/component';
import { computed, get, set } from '@ember/object';
import { isPresent } from '@ember/utils';
import { run, later } from '@ember/runloop';
import { FOCUSSABLE_SELECTOR } from 'freshservice/constants/common/a11y-selectors';
import keyStrokes from 'freshservice/constants/keyboard-code-enums';


export default Component.extend({
	// property which handles modal show/hide state
	toggleModal: false,
	// add additional classes to modal
	modalClassBindings: '',
	// passing left or right makes the current modal as a sidemodal and open's in the direction mentioned
	sideModalDirection: '',
	modalTitle: '',
	// overriding defaultModal as false make's the current modal a contextual component allowing to modify header and footer
	defaultModal: true,
	confirmModal: false,
	closeOnEscape: true,
	closeOnOutsideClick: true,
	showSubmit: true,
	submitButtonClassBindings: '',
	showCancel: true,
	showCancelConfirmation: false,
	cancelButtonClassBindings: '',
	submitDisabled: false,
	translucentOverlay: true,
	overlayPosition: "sibling",
	exceptionClassToCloseOnEsc: 'basic-dropdown-item, ember-power-calendar-day',

	submitBtnText: computed('submitText', function(){
		return get(this, 'submitText') || get(this,'intl').t('fs.common.submit');
	}),

	cancelBtnText: computed('cancelText', function(){
		return get(this, 'cancelText') || get(this,'intl').t('fs.common.cancel');
	}),

	backBtnText: computed('backButtonText', function(){
		return get(this, 'backButtonText') || get(this,'intl').t('fs.common.back');
	}),

	init() {
		this._super(...arguments);
		if(this.toggleModal) {
			run.next(() => {
				// Note: We are adding role and tabindex properties explicitly as the Addon does not support A11y
				let modal = document.querySelectorAll(`[class*='${this.containerClass}']`) || document.querySelectorAll('#modal-overlays');
				modal = modal[modal.length - 1];
				if(modal) {
					let modalInnerDialog = modal.querySelector('[role="dialog"]');
					if (modalInnerDialog) {
						get(this, 'ariaLabelledBy') && modalInnerDialog.setAttribute('aria-labelledby', get(this, 'ariaLabelledBy'));
						get(this, 'ariaDescribedBy') && modalInnerDialog.setAttribute('aria-labelledby', get(this, 'ariaDescribedBy'));
						get(this, 'ariaLabel') && modalInnerDialog.setAttribute('aria-label', get(this, 'ariaLabel'));
					}
					const focusElementSelector = this.canShowBackButton ? '.back-btn' : '[role="dialog"]'
					modal.querySelector(focusElementSelector)?.focus();
					modal.querySelector('.focus-indicator-top')?.classList.add('initial-load');
				}
			})
		}
	},

	// computes classnames passed and set's on the main modal dialog
	containerClass: computed('sideModalDirection', function(){
		let defaultModal = `${get(this, 'modalClassBindings')}`;

		if(isPresent(get(this, 'sideModalDirection'))){
			let direction = get(this, 'sideModalDirection') === 'left' ? 'ember-modal-side-left' : 'ember-modal-side-right';
			return `${defaultModal} ember-modal-side ${direction}`;
		} else {
			defaultModal = `${defaultModal} ember-modal-center`;
		}

		if(get(this, 'confirmModal')){
			return `${defaultModal} ember-modal-confirm`;
		}

		return defaultModal;
	}),

	filterVisible(elements) {
		let filteredElements = [];
		elements.forEach((elem) => {
			if (!(window.getComputedStyle(elem).display === "none"
				|| window.getComputedStyle(elem).visibility === "hidden")) {
				filteredElements.push(elem);
			}
		});
		return filteredElements;
	},

	// an action can be passed to override this function
	submitAction() { },

	actions: {
		backAction() {
			if (get(this, 'cancelConfirmation') && !get(this, 'showCancelConfirmation')) return set(this, 'showCancelConfirmation', true);
			this.toggleProperty('toggleModal');
			if (get(this, 'backAction')) get(this, 'backAction')();
			if (get(this, 'modalTriggerId')) document.querySelector(get(this, 'modalTriggerId'))?.focus();
		},

		closeModel(eventOrIsOutSideClick) {
			if(eventOrIsOutSideClick) {
				const event = eventOrIsOutSideClick;
				//Skip closing modal on escape key press if the target element has any of the exception classes(dropdown, date field etc) - Should only close the dropdown and not the modal
				const isEscapeKey = event?.keyCode == keyStrokes.ESCAPE;
				
				if(isEscapeKey) {
					const hasExceptions = event?.target?.classList && Array.from(event.target.classList).some(
						(cls) => get(this, 'exceptionClassToCloseOnEsc').split(',').includes(cls)
					);
					if(hasExceptions){
						return;
					}
				}
			}
			if((!eventOrIsOutSideClick || get(this, 'closeOnOutsideClick')) && get(this, 'toggleModal')){

				// cancelConfirmation: CancelConfirmation: is from parent scope, where it determines whether a confirmation dialog is displayed or not
				// showCancelConfirmation: is from local scope, which show the DOM of the confirmation dialog

				if (get(this, 'cancelConfirmation') && !get(this, 'showCancelConfirmation')) return set(this, 'showCancelConfirmation', true);
				this.toggleProperty('toggleModal');
				if(get(this, 'closeAction')) get(this, 'closeAction')();
				if(this.modalTriggerId) {
					later(this, () => {
						document.querySelector(this.modalTriggerId)?.focus();
					}, 0);
				}
			}
		},

		toggleModal() {
			this.toggleProperty('toggleModal');
		},

		showCancelConfirm() {
			set(this, 'showCancelConfirmation', true);
		},

		confirmCloseModel() {
			if (get(this, 'canShowBackButton')) return this.send('backAction');
			return this.send('closeModel');
		},

		closeConfirmation() {
			this.toggleProperty('showCancelConfirmation');
		},

		focusManageBottom(e) {
			
			let focusableElements = e.currentTarget.parentElement.querySelectorAll(FOCUSSABLE_SELECTOR);
			let visibleFocusElements = this.filterVisible(focusableElements);
			visibleFocusElements[1].focus();
		},

		focusManageTop(e) {
			let currentTarget = e.currentTarget;
			let focusableElements = e.currentTarget.parentElement.querySelectorAll(FOCUSSABLE_SELECTOR);
			let visibleFocusElements = this.filterVisible(focusableElements);

			if (currentTarget.classList.contains('initial-load')) {
				currentTarget.classList.remove('initial-load');
				visibleFocusElements[1].focus();
			}
			else {
				visibleFocusElements[visibleFocusElements.length - 2].focus();
			}
		}
	}
});
