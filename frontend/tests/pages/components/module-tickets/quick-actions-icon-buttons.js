import { create, isVisible } from 'ember-cli-page-object';

export default create({
	editIconButton: isVisible('[data-test-id="edit-ticket"] .quick-actions-icon'),
	editLabel: isVisible('[data-test-id="edit-ticket"] .quick-actions-label'),
	shareIconButton: isVisible('[data-test-id="share-action-dropdown-trigger"] .quick-actions-icon'),
	shareLabel: isVisible('[data-test-id="share-action-dropdown-trigger"] .quick-actions-label'),
	addNoteIconButton: isVisible('[data-test-id="add-note-btn"] .quick-actions-icon'),
	addNoteLabel: isVisible('[data-test-id="add-note-btn"] .quick-actions-label'),
	closeIconButton: isVisible('[data-test-id="close-button"] .quick-actions-icon'),
	closeLabel: isVisible('[data-test-id="close-button"] .quick-actions-label'),
});
