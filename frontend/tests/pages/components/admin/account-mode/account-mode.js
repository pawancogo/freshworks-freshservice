import { create, count, text, isVisible, clickable } from 'ember-cli-page-object';

export default create({
	accountModes: count('[data-test-id="am-list-container"] article'),
	defaultSelectedAccountMode: count('[data-test-id="am-list-container"] article.selected'),
	accountModeName: text('[data-test-id="am-list-container"] article.selected .heading'),
	amSelectedButton: isVisible('[data-test-id="am-list-container"] article.selected [data-test-id="selected-btn"]'),
	amSelectButton: isVisible('[data-test-id="am-list-container"] article.selected [data-test-id="select-btn"]'),
	selectDiffAccountMode: clickable('[data-test-id="am-list-container"] [data-test-id="select-btn"]'),
	diffAmModalTitle: text('.switch-account-mode-modal #modal-title'),
	switchAmButton: clickable('.switch-account-mode-modal .ember-modal-footer [data-test-id="modal-submit"]')
});
