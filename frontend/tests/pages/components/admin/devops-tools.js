import {
	create,
	isVisible,
	collection,
	clickable,
	fillable,
	text,
	hasClass,
	property,
	count,
} from 'ember-cli-page-object';
import { triggerEvent } from '@ember/test-helpers';

let SELECTORS = {
	LANDING_TITLE: '[data-test-id="dt-landing-title"]',
	LANDING_SUB_TITLE: '[data-test-id="dt-landing-sub-title"]',
	INTEGRATION_HELP_LINK: '[data-test-id="dt-integration-help-link"]',
	INTEGRATION_LIST_TITLE: '[data-test-id="dt-list-title"]',
	INTEGRATION_LIST_SUB_TITLE: '[data-test-id="dt-list-sub-title"]',
	GALLER_ITEM: '[data-test-id="dt-gallery-item"] [data-test-id="install-btn"]',
	GALLERY_APP_LIST_COUNT: '[data-test-id="dt-gallery-app-list"]',
	INSTALLED_ICON: '[data-test-id="installed-icon"]',
	SIDE_PANE: '.ember-modal-dialog',

	CONNECTION_ENTITY_APP_INFO: '#connections [data-test-id="entity-app-info"]',
	RECIPE_ENTITY_APP_INFO: '#recipes [data-test-id="entity-app-info"]',

	CREATE_NEW_CONNECTION_BTN: '#connections [data-test-id="create-new-entity-btn"]',
	CREATE_NEW_RECIPE_BTN: '#recipes [data-test-id="create-new-entity-btn"]',
	CREATE_ENTITY_BTN: '[data-test-id="new-entity-btn"]',
	CONNECTION_ENTITY_NAME: '#connections [data-test-id="entity-name"]',
	RECIPES_ENTITY_NAME: '#recipes [data-test-id="entity-name"]',
	OPEN_EDIT_MODAL: '[data-test-id="open-edit-popup"]',
	OPEN_DELETE_MODAL: '[data-test-id="open-delete-popup"]',
	CONNECTION_RECIPE_DELETE_SUBMIT: '.connection-recipe-delete-modal [data-test-id="modal-submit"]',
	BACK_TO_RECIPE_BTN: '[data-test-id="back-to-recipe-btn"]',
	CONNECTION_TAB: '.app-detail-wrapper [data-test-id="connections-tab"]',
	RECIPE_TAB: '.app-detail-wrapper [data-test-id="recipes-tab"]',
	OVERVIEW_TAB: '.app-detail-wrapper [data-test-id="overview-tab"]',
	EDIT_APP_SETTINGS: '[data-test-id="edit-app-setting"]',
	EMPTY_STATE_CONNECTION: '#connections [data-test-id="empty-state-wrapper"]',
	EMPTY_STATE_RECIPES: '#recipes [data-test-id="empty-state-wrapper"]',
	CREATE_RECIPE_CARD: '.recipes-list .empty-state-buttons [id="create-recipe-manual"]',
	IMPORT_RECIPE_CARD: '.recipes-list [id="import-recipe"]',

	EXPORT_RECIPE_BUTTON: '[data-test-id="recipe-export"]',
	IMPORT_RECIPE_BUTTON: '[data-test-id="recipe-import"]',
	HELP_VIDEO_BTN: '[data-test-id="help-videos-btn"]',
	HELP_VIDEO_CONTAINER: '.app-demo-video-container',
	HELP_VIDEO_DROPDOWN_CONTENT: '.help-video-dropdown-content li',

	EXPORT_RECIPE_MODAL: '.export-recipe-modal',
	EXPORT_RECIPE_TITLE: '.export-recipe-modal [data-test-id="title"]',
	EXPORT_RECIPE_DESCRIPTION: '.export-recipe-modal [data-test-id="description"]',
	EXPORT_RECIPE_HOW_TO_LINK: '.export-recipe-modal [data-test-id="link-learn-export-recipe"]',
	EXPORT_RECIPE_INFO: '.export-recipe-modal [data-test-id="recipes-info-banner"]',
	EXPORT_RECIPE_SELECT_ALL: '.export-recipe-modal [id="export-recipes-select-all"]',
	EXPORT_RECIPE_SELECT_ITEM: '.export-recipe-modal li[data-test-id="export-recipes-select-item"]',
	EXPORT_RECIPE_SUBMIT_BUTTON: '.export-recipe-modal [data-test-id="modal-submit"]',
	EXPORT_RECIPE_CANCEL_BUTTON: '.export-recipe-modal [data-test-id="modal-cancel"]',


	IMPORT_RECIPE_MODAL: '.import-recipe-modal',
	IMPORT_RECIPE_TITLE: '.import-recipe-modal [data-test-id="title"]',
	IMPORT_RECIPE_DESCRIPTION: '.import-recipe-modal [data-test-id="description"]',
	IMPORT_RECIPE_HOW_TO_LINK: '.import-recipe-modal [data-test-id="link-learn-import-recipe"]',
	IMPORT_RECIPE_INFO: '.import-recipe-modal [data-test-id="recipes-info-banner"]',
	IMPORT_RECIPE_ATTACH_FILES_INFO: '.import-recipe-modal .import-recipe-attach-files-info',
	IMPORT_RECIPE_INPUT_UPLOAD_BUTTON: '.import-recipe-modal .attach-files-btn',
	IMPORT_RECIPE_SUBMIT_BUTTON: '.import-recipe-modal [data-test-id="modal-submit"]',
	IMPORT_RECIPE_CANCEL_BUTTON: '.import-recipe-modal [data-test-id="modal-cancel"]',


	ADD_EDIT_CONNECTION_RECIPE_MODAL: '.connection-recipe-modal',
	MARKETPLACE_MODAL: '.marketplace.ember-modal-side',
	CLOSE_ENTITY_ACTION: '.connection-recipe-modal [data-test-id="ember-modal-close"]',
	ENTITY_FORM_SUBMIT: '#connection-recipe-form-modal-footer .form-button--submit',
	CONNECTION_FIELD_NAME: '[data-test-field-name="connectionName"] input',
	TRIPLE_DOTS_BTN: '[data-test-id="drop-down-btn-more-dots"] .ember-basic-dropdown-trigger',
	TOGGLE_SWITCH_BTN: '#recipes .toggle-switch input',
	CREDENTIAL_NAME: 'input[name="credential[name]"]',
	CREDENTIAL_PERSONAL_TOKEN: 'input[name="credential[personalAccessToken]"]',
	BACK_TO_RECIPE: '[data-test-id="back-to-recipe-btn"]',
	RECIPE_NAME_FIELD: '#new-recipe-form [name="recipe[name]"]',
	NEW_CREDENTIAL_FORM: '.new-credential-wrapper',
	SELECT_CREDENTIAL_RADIO_FIELDS: '.choose-credential-type .radio-field',
	OVERVIEW_IFRAME: '.app-detail-wrapper .overview-iframe iframe',
	OVERVIEW_EMPTY_STATE: '.app-detail-wrapper .overview-iframe .overview-empty-state',
	GO_TO_DASHBOARD: '[data-test-id="go-to-dashboard"]',
};

export default create({
	// texts
	landingTitle: text(SELECTORS.LANDING_TITLE),
	landingSubTitle: collection(SELECTORS.LANDING_SUB_TITLE, {
		content: text(this)
	}),
	integrationHelpLink: text(SELECTORS.INTEGRATION_HELP_LINK),
	integrationListTitle: text(SELECTORS.INTEGRATION_LIST_TITLE),
	integrationListSubTitle: text(SELECTORS.INTEGRATION_LIST_SUB_TITLE),
	connectionEntityRowText: text(SELECTORS.CONNECTION_ENTITY_NAME),
	recipesEntityRowText: text(SELECTORS.RECIPES_ENTITY_NAME),
	connectionEntityAppInfo: text(SELECTORS.CONNECTION_ENTITY_APP_INFO),
	recipeEntityAppInfo: text(SELECTORS.RECIPE_ENTITY_APP_INFO),
	formBtnText: text(SELECTORS.ENTITY_FORM_SUBMIT),

	// collections
	galleryAppListCont: collection(SELECTORS.GALLERY_APP_LIST_COUNT, {
		galleryItem: collection(SELECTORS.GALLER_ITEM)
	}),

	//hasclass
	recipeTabDisabled: hasClass('disabled', SELECTORS.RECIPE_TAB),
	newConnectionDisabled: hasClass('disabled', SELECTORS.CREATE_NEW_CONNECTION_BTN),
	newRecipeDisabled: hasClass('disabled', SELECTORS.CREATE_NEW_RECIPE_BTN),

	//clickables
	galleryItem: clickable(SELECTORS.GALLER_ITEM),
	createEntityBtn: clickable(SELECTORS.CREATE_ENTITY_BTN),
	editEntity: clickable(SELECTORS.OPEN_EDIT_MODAL),
	deleteEntity: clickable(SELECTORS.OPEN_DELETE_MODAL),
	editApp: clickable(SELECTORS.EDIT_APP_SETTINGS),
	backToRecipeBtn: clickable(SELECTORS.BACK_TO_RECIPE_BTN),
	overviewTab: clickable(SELECTORS.OVERVIEW_TAB),
	connectionTab: clickable(SELECTORS.CONNECTION_TAB),
	recipeTab: clickable(SELECTORS.RECIPE_TAB),
	entityFormSubmit: clickable(SELECTORS.ENTITY_FORM_SUBMIT),
	connectionEntityRowClick: clickable(SELECTORS.CONNECTION_ENTITY_NAME),
	showCreateConnectionStep: clickable(SELECTORS.ENTITY_FORM_SUBMIT),
	recipesEntityRowClick: clickable(SELECTORS.RECIPES_ENTITY_NAME),
	createNewConnectionBtnClick: clickable(SELECTORS.CREATE_NEW_CONNECTION_BTN),
	closeEntityAction: clickable(SELECTORS.CLOSE_ENTITY_ACTION),
	tripleDotBtn: clickable(SELECTORS.TRIPLE_DOTS_BTN),
	toggleSwitchBtn: clickable(SELECTORS.TOGGLE_SWITCH_BTN),
	backToRecipe: clickable(SELECTORS.BACK_TO_RECIPE),
	entityDeleteModal: clickable(SELECTORS.CONNECTION_RECIPE_DELETE_SUBMIT),
	selectCredentialRadioBtn: collection(SELECTORS.SELECT_CREDENTIAL_RADIO_FIELDS, { click: clickable('input') }),
	clickCreateRecipeManualCard: clickable(SELECTORS.CREATE_RECIPE_CARD),
	clickImportRecipeCard: clickable(SELECTORS.IMPORT_RECIPE_CARD),

	//fillable
	fillConnectionName: fillable(SELECTORS.CONNECTION_FIELD_NAME),
	fillRecipeName: fillable(SELECTORS.RECIPE_NAME_FIELD),
	fillCredentialName: fillable(SELECTORS.CREDENTIAL_NAME),
	fillPersonalToken: fillable(SELECTORS.CREDENTIAL_PERSONAL_TOKEN),

	// visibility
	isSidePaneVisible: isVisible(SELECTORS.SIDE_PANE),
	isInstalledIconVisible: isVisible(SELECTORS.INSTALLED_ICON),
	isEmptyStateConnectionVisible: isVisible(SELECTORS.EMPTY_STATE_CONNECTION),
	isEmptyStateRecipeVisible: isVisible(SELECTORS.EMPTY_STATE_RECIPES),
	connectionModal: isVisible(SELECTORS.ADD_EDIT_CONNECTION_RECIPE_MODAL),
	newCredentialForm: isVisible(SELECTORS.NEW_CREDENTIAL_FORM),
	createNewEntityBtnVisible: isVisible(SELECTORS.CREATE_NEW_ENTITY_BTN),
	deleteEntityVisible: isVisible(SELECTORS.OPEN_DELETE_MODAL),
	marketPlaceModalVisible: isVisible(SELECTORS.MARKETPLACE_MODAL),
	overviewTabIframe: isVisible(SELECTORS.OVERVIEW_IFRAME),
	overviewTabEmptyState: isVisible(SELECTORS.OVERVIEW_EMPTY_STATE),
	isGoToDashboardBtnVisible: isVisible(SELECTORS.GO_TO_DASHBOARD),

	// Export feature
	openExportRecipeModal: clickable(SELECTORS.EXPORT_RECIPE_BUTTON),
	isExportRecipeModalOpen: isVisible(SELECTORS.EXPORT_RECIPE_MODAL),

	//help videos
	helpVideoBtn: isVisible(SELECTORS.HELP_VIDEO_BTN),
	helpVideoContainer: isVisible(SELECTORS.HELP_VIDEO_CONTAINER),
	helpVideoDropdownCount: count(SELECTORS.HELP_VIDEO_DROPDOWN_CONTENT),

	exportRecipeTitle: text(SELECTORS.EXPORT_RECIPE_TITLE),
	exportRecipeDescription: text(SELECTORS.EXPORT_RECIPE_DESCRIPTION),
	exportRecipeHowToLinkText: text(SELECTORS.EXPORT_RECIPE_HOW_TO_LINK),
	exportRecipeInfo: text(SELECTORS.EXPORT_RECIPE_INFO),

	exportRecipeSelectAllText: text(SELECTORS.EXPORT_RECIPE_SELECT_ALL),
	exportRecipeSelectAll: clickable(SELECTORS.EXPORT_RECIPE_SELECT_ALL),

	exportRecipeSubmit: clickable(SELECTORS.EXPORT_RECIPE_SUBMIT_BUTTON),
	exportRecipeSubmitText: text(SELECTORS.EXPORT_RECIPE_SUBMIT_BUTTON),
	exportRecipeCancel: clickable(SELECTORS.EXPORT_RECIPE_CANCEL_BUTTON),

	exportRecipesList: collection(SELECTORS.EXPORT_RECIPE_SELECT_ITEM, {
		content: text(this),
		inputSelect: clickable('input'),
		isInputChecked: property('checked', 'input'),
	}),

	// Import Feature
	openImportRecipeModal: clickable(SELECTORS.IMPORT_RECIPE_BUTTON),
	isImportRecipeModalOpen: isVisible(SELECTORS.IMPORT_RECIPE_MODAL),
	importRecipeTitle: text(SELECTORS.IMPORT_RECIPE_TITLE),
	importRecipeDescription: text(SELECTORS.IMPORT_RECIPE_DESCRIPTION),
	importRecipeHowToLinkText: text(SELECTORS.IMPORT_RECIPE_HOW_TO_LINK),
	importRecipeInfo: text(SELECTORS.IMPORT_RECIPE_INFO),
	importRecipeInputUploadButton: clickable(SELECTORS.IMPORT_RECIPE_INPUT_UPLOAD_BUTTON),
	importRecipeRemainingFiles: text(SELECTORS.IMPORT_RECIPE_ATTACH_FILES_INFO),
	importRecipeSubmit: clickable(SELECTORS.IMPORT_RECIPE_SUBMIT_BUTTON),
	importRecipeButtonDisabled: property('disabled', SELECTORS.IMPORT_RECIPE_BUTTON),
	importRecipeSubmitText: text(SELECTORS.IMPORT_RECIPE_SUBMIT_BUTTON),
	importRecipeCancel: clickable(SELECTORS.IMPORT_RECIPE_CANCEL_BUTTON),
	async addAttachment(fileName) {
		await triggerEvent('input#attach_file', 'change', { files: [new Blob([fileName])] });
	}
});
