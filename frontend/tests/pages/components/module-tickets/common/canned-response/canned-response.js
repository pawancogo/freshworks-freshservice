import { create, isVisible, fillable, clickable, collection, text, triggerable } from 'ember-cli-page-object';
import { find } from '@ember/test-helpers';

export default create({
		isNewBtnVisible: isVisible('[data-test-id="new-btn-link"]'),
		fillSearchBar: fillable('[data-test-id="search-field"]'),
		triggerSearch: triggerable('keyup', '[data-test-id="search-field"]', { eventProperties: { keyCode: 13 } }),
		isSearchVisible: isVisible('[data-test-id="search-field"]'),
		isFolderDropdownVisible: isVisible('.cr-dropdown'),
		isAutocompleteDropdownVisible: isVisible('.cr-autocomplete'),
		folderCannedItems: collection('[data-test-id="folder-canned-items"] [data-test-id="canned-item"]', {
				title: text('[data-test-id="item-title"]'),
				addBtnHover: triggerable('mouseover', '[data-test-id="add-item-btn"]'),
				clickAddBtn: clickable('[data-test-id="add-item-btn"]'),
				addBtnVisible: isVisible('[data-test-id="add-item-btn"]'),
				clickItem: clickable('[data-test-id="item-title"]'),
				isDescriptionRichBodyVisible: isVisible('[data-test-id="description-rich-body"]'),
			findDescriptionRichBody: () => find('[data-test-id="description-rich-body"] [data-test-id="rich-text-content"]').innerHTML.trim(),
				isAttachmentVisible: isVisible('[data-test-id="attached-file"]')
		}),
		localStorageCannedItems: collection('[data-test-id="localstorage-canned-items"] [data-test-id="canned-item"]', {
				title: text('[data-test-id="item-title"]'),
		}),
		searchedCannedItems: collection('[data-test-id="searched-canned-items"] [data-test-id="canned-item"]', {
				title: text('[data-test-id="item-title"]'),
		}),
		isEmptyStateVisible: isVisible('[data-test-id="empty-state"]'),
		folderDropdownSelectedItem: text('.cr-dropdown .ember-power-select-selected-item'),
		autocompleteDropdownSelectedItem: text('.cr-autocomplete .ember-power-select-selected-item'),
});
