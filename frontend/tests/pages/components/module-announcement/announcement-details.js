import {
	clickable,
	create,
	isVisible,
	text
} from 'ember-cli-page-object';

// fields
let moreButton = '[data-test-id="announcement-more-button"]';
let editButton = '[data-test-id="announcement-edit-btn"]';
let deleteButton = '[data-test-id="announcement-delete-btn"]';
let announcementForm = '[data-test-id="announcement-form"]';
let workspace = '[data-test-field-name="workspaceId"] .ws-name';
let createdBy = '[data-test-id="announcement-created-by"]';
let createdAt = '[data-test-id="announcement-created-at"]';
let managedBy = '[data-test-id="managed-by-field"]';
let content = '[data-test-id="announcement-content"]'

export default create({

// visitable
isMoreButtonVisible: isVisible(moreButton),
isEditButtonVisible: isVisible(editButton),
isDeleteButtonVisible: isVisible(deleteButton),
isAnnouncementFormVisible: isVisible(announcementForm),
isWorkspaceIdVisible: isVisible(workspace),

// get text
createdByText: text(createdBy),
createdAtText: text(createdAt),
managedByText: text(managedBy),
contentText: text(content),
workspaceText: text(workspace),

//clicks
clickMoreButton: clickable(moreButton),
clickEditButton: clickable(editButton),
clickDeleteButton: clickable(deleteButton),
contactGroupsBadge: {
	scope: '[data-test-id="contact-group-badge"]',
},
clientsBadge: {
	scope: '[data-test-id="client-badge"]',
}
})
