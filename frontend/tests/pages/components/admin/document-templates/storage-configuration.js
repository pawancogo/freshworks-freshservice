import { create, isVisible, clickable, text, collection } from 'ember-cli-page-object';
import textareaWithPlaceholders from 'freshservice/tests/pages/components/admin/document-templates/textarea-with-placeholders';

export default create({
	isAppsListVisible: isVisible('.storage-configuration-content .apps-list'),
	isInstallSharepointButtonPresent: isVisible(
		'[id="SharePoint Integration-install"]'
	),
	installSharepointButton: clickable('[id="SharePoint Integration-install"]'),
	isInstallGoogleDriveButtonPresent: isVisible(
		'[id="Google Drive-install"]'
	),
	installGoogleDriveButton: clickable('[id="Google Drive-install"]'),
	isStorageAppModalVisible: isVisible('.storage-app-modal'),
	isMarketplaceContentVisible: isVisible('#marketplace-app-content'),
	isStorageAppSelectDropdownVisible: isVisible(
		'[data-test-id="storage-app-select-dropdown"]'
	),
	isErrorVisible: isVisible('.storage-configuration-content .placeholder-textarea-hint.error'),
	isStorageAppWarningAlertVisible: isVisible('.storage-app-warning-alert'),
	isStorageRootFolderOptionsVisible: isVisible('[data-test-id="storage-root-folder-options"]'),
	storageRootFolderMyDriveButton: clickable('#storage-root-folder-my-drive'),
	storageRootFolderSharedDrivesButton: clickable('#storage-root-folder-shared-drives'),

	// Storage app dropdown selectors
	storageAppDropdown: {
		scope: '[data-test-id="storage-app-select-dropdown"]',
		trigger: clickable('.ember-power-select-trigger'),
		selectedItem: text('.ember-power-select-selected-item'),
		options: collection('.ember-power-select-option', {
			text: text(),
			click: clickable()
		})
	},
	
	// Storage path textarea
	storagePathTextarea: textareaWithPlaceholders
});
