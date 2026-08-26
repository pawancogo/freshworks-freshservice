import {
	create,
	isVisible,
	clickable,
	collection,
	text,
	attribute,
	fillable,
} from 'ember-cli-page-object';
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';

export default create({
	clickAnnouncementsBtn: clickable('[data-test-id=announcement-model-btn]'),
	closeAnnouncementModal: clickable('[data-test-id=modal-cancel]'),
	announcementBanner: {
		scope: '[data-test-id=announcement-banner]',
		title: text('#banner-title'),
		list: collection('[data-test-id^=announcement-banner-]', {
			dataTestId: attribute('data-test-id', this),
			isDetailsBtnVisible: isVisible('[data-test-id^=ab-details-btn-]'),
			clickDetailsBtn: clickable('[data-test-id^=ab-details-btn-]'),
			isMarkReadBtnVisible: isVisible('[data-test-id^=ab-read-btn-]'),
			clickMarkReadBtn: clickable('[data-test-id^=ab-read-btn-]'),
			title: text('[data-test-id^=ab-title-]'),
			username: text('[data-test-id^=ab-username-]'),
			body: text('[data-test-id^=ab-description-]'),
		}),
		isNavigationVisible: isVisible('.page-nav-wrap'),
		clickPrev: clickable('.btn-prev'),
		clickNext: clickable('.btn-next'),
	},
	announcementModal: {
		scope: '.announcements-modal',
		title: text('[data-test-id=announcement-title]'),
		isNewBtnVisible: isVisible('[data-test-id=announcement-create]'),
		openFilterDropdown: () => clickTrigger('[data-test-id=filter-announcemts]'),
		filters: collection('.announcement-dd-filter button'),
		isFilterDropdownVisible: isVisible('[data-test-id=filter-announcemts]'),
		isListVisible: isVisible('[data-test-id=announcement-cards]'),
		list: collection('[data-test-id^=announcement-card-]', {
			showDetails: clickable('button'),
			title: text('.card-title'),
		}),
		details: {
			title: text('[data-test-id="announcement-show-title"]'),
			clickPrev: clickable('[data-test-id=pageNavPrev]'),
			clickNext: clickable('[data-test-id=pageNavNext]'),
			cancelDelete: clickable('[data-test-id=delete-popup-cancel]'),
			confirmDelete: clickable('[data-test-id="delete-popup-delete"]'),
			notFoundMessage: text('.announcement-empty-state'),
		},
		emptyState: {
			scope: '[data-test-id="announcement-empty-state"]',
			clickNewBtn: clickable('[data-test-id="empty-state-new-btn"]'),
			clickAllBtn: clickable('[data-test-id="empty-state-all-btn"]'),
		},
		isAnnouncementFormVisible: isVisible('[data-test-id=announcement-form]'),
		clickAnnouncementBackBtn: clickable('[data-test-id=announcement-back]'),
		fillFormTitle: fillable('[data-test-field-name=title] input'),
		unsavedPopup: {
			scope: '[data-test-id=unsave-popuop]',
			cancel: clickable('[data-test-id=unsave-popup-cancel]'),
			confirm: clickable('[data-test-id=unsave-popup-proceed]'),
		},
		closeModal: clickable('[data-test-id="ember-modal-close"]')
	},
});
