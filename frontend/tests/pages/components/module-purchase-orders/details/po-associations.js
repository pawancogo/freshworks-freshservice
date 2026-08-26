import {
	create, isVisible, clickable, collection, text, is, fillable, triggerable, value
} from 'ember-cli-page-object';
import { find } from '@ember/test-helpers';

export default create({
	isNoAssociationsImgVisible: isVisible('[data-test-id=no-associations-img]'),
	noAssociationsLabel: text('[data-test-id=no-associations-label]'),
	isAssociateBtn1Visible: isVisible('[data-test-id=po-associate-btn-1]'),
	clickAssociateBtn1: clickable('[data-test-id=po-associate-btn-1]'),
	isAssociateBtn2Visible: isVisible('[data-test-id=po-associate-btn-2]'),
	clickAssociateBtn2: clickable('[data-test-id=po-associate-btn-2]'),
	associatedSRCards: collection('[data-test-id^=associated-sr-card-]', {
		workspaceLogoText: text('[data-test-id=ws-logo]'),
		title: text('[data-test-id^=ac-title-]'),
		clickTitle: clickable('[data-test-id^=ac-title-]'),
		createdBy: text('[data-test-id^=ac-createdBy-]'),
		responderName: text('[data-test-id^=ac-responder-]'),
		status: text('[data-test-id^=ac-status-]'),
		removeAssociation: clickable('[data-test-id^=ac-delete-btn-]'),
	}),
	associateModal: {
		scope: '.associate-service-request-modal',
		title: text('#modal-title'),
		isSearchFieldVisible: isVisible('[data-test-id=sr-search-field]'),
		searchFieldText: value('[data-test-id=sr-search-field]'),
		fillSearchField: fillable('[data-test-id=sr-search-field]'),
		clearSearchText: clickable('.search-clear'),
		triggerKeyUpOnSearchField: triggerable('keyup', '[data-test-id=sr-search-field]'),
		serviceRequestCards: collection('[data-test-id^=po-sr-card-]', {
			isCheckBoxVisible: isVisible('[data-test-id^=associate-checkbox-]'),
			markChecked: clickable('label'),
			isChecked: is(':checked', '[data-test-id^=associate-checkbox-]'),
			title: text('[data-test-id^=po-sr-title-]'),
			status: text('[data-test-id^=po-sr-status-]'),
		}),
		scrollToBottom: () =>
			find('[data-test-id=ui-modal-body]').scrollTop = find('[data-test-id=ui-modal-body]').scrollHeight,
		emptyAssociationErrorText: text('[data-test-id=empty-sr-association-error]'),
		clickAssociate: clickable('[data-test-id=modal-submit]'),
		cancelAssociate: clickable('[data-test-id=modal-cancel]'),
	},
	dissociateModal: {
		scope: '.sr-dissociate-confirm-modal',
		title: text('[data-test-id=dissociate-modal-title]'),
		warningText: text('[data-test-id=dissociate-modal-warning]'),
		serviceRequestTitle: text('[data-test-id=dissociate-modal-sr-title]'),
		clickDissociateBtn: clickable('[data-test-id=modal-submit]'),
	}
});
