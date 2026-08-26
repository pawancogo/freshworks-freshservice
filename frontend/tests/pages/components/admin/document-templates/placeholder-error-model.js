import { create, isVisible, count, text, clickable } from 'ember-cli-page-object';

export default create({
	placeholderErrorModelVisible: isVisible('.placeholder-error-info-modal'),
	errorPlaceholderListCount: count('[data-test-id="error-placeholder-list"] li'),
	placeholderErrorBannerText: text('.placeholder-error-info-modal .alert-error .content'),
	placeholderErrorDesc: text('[data-test-id="placeholder-error-desc"]'),
	placeholderModalSubmit: clickable('.placeholder-error-info-modal [data-test-id="modal-submit"]')
});
