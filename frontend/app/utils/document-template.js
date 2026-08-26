import window from 'ember-window-mock';
import { htmlSafe } from '@ember/template';
import ENV from 'freshservice/config/environment';
import { STORAGE_PROVIDER_NAMES } from 'freshservice/constants/admin/document-templates/storage-configuration';
import { run } from '@ember/runloop';

const workspaceIdFromUrl = () => {
	if(ENV.environment === 'test') return '';

	let match = window.location.pathname.match(/^\/ws\/(\d+)\//);
	return match ? match[1] : '';
};

const getUnsupportedPlaceholdersInStoragePath = (storagePath, allPlaceholdersMap) => {
	const unsupportedPlaceholders = [];
	[...storagePath.matchAll(/\{\{(.*?)\}\}/g)].forEach((match) => {
		const placeholder = match[0];
		if (!allPlaceholdersMap?.[placeholder]) {
			unsupportedPlaceholders.push(placeholder);
		}
	});

	return unsupportedPlaceholders;
}

const getInvalidCharactersInStoragePath = (storagePath, intl) => {
	// Rule 1: Find invalid characters
	const invalidCharsRegex = /[\\:;*?"<>|]/g;
	let found = storagePath.match(invalidCharsRegex);
	const invalidChars = [];
	if (found) {
		invalidChars.push(...new Set(found)); // unique invalid characters
	}
	const folders = storagePath.split("/");
	// Rule 2: Cannot start with ~ or .
	if (folders.some(folder => /^[~.]/.test(folder))) {
		invalidChars.push(`${intl.t("fs.common.operators.starts_with")} ~ or .`);
	}
	// Rule 3: Cannot end with ~ or .
	if (folders.some(folder => /[~.]$/.test(folder))) {
		invalidChars.push(`${intl.t("fs.common.operators.ends_with")} ~ or .`);
	}

	return invalidChars;
}

const getStorageAppAdditionalInfo = (storageApp, intl, selectedStorageRootFolder) => {
	const config = {
		'default': {
			prefix: storageApp?.siteUrl || '',
			prefixTooltip: intl.t("fs.module_admin.document_templates.storage_configuration.account_url_info")
		},
		[STORAGE_PROVIDER_NAMES.GOOGLE_DRIVE]: {
			prefix: selectedStorageRootFolder ? `${selectedStorageRootFolder}/` : '',
			prefixTooltip: htmlSafe(intl.t("fs.module_admin.document_templates.storage_configuration.google_drive_info", { root_folder: selectedStorageRootFolder || '' }))
		}
	};

	return config[storageApp?.storageProviderName] || config['default'];
}

const headerAndTabContainerHeight = () => {
	const getHeight = (selector) => document.querySelector(selector)?.offsetHeight || 0;

	const headerHeight = getHeight('.templates-form-page .page_layout__title-bar');
	const tabContainer = document.querySelector('.templates-form-page .form-container-layout .tabs-container');
	const formContainerLayout = document.querySelector('.templates-form-page .form-container-layout');
	const docTicketDeleteContainerHeight = getHeight('.templates-form-page #doc-ticket-relationship');

	let tabContainerHeight = 0;
	let formPaddingTop = 0;

	if (tabContainer) {
		const tabStyles = window.getComputedStyle(tabContainer);
		tabContainerHeight =
			tabContainer.offsetHeight +
			parseFloat(tabStyles.marginTop) +
			parseFloat(tabStyles.marginBottom);
	}

	if (formContainerLayout) {
		formPaddingTop = parseFloat(window.getComputedStyle(formContainerLayout).paddingTop);
	}

	const additionalOffset = 4;

	return (
		headerHeight +
		formPaddingTop +
		tabContainerHeight +
		docTicketDeleteContainerHeight +
		additionalOffset
	);
}

const preventFormFocusScroll = () => {
	run.schedule('afterRender', () => {
		const formEl = document.querySelector('.templates-form-page .doc-temp-form');
		if (formEl) {
			const originalFocus = formEl.focus.bind(formEl);
			formEl.focus = function() {
				originalFocus({ preventScroll: true });
			};
		}
	});
};

export { 
	workspaceIdFromUrl,
	getUnsupportedPlaceholdersInStoragePath,
	getInvalidCharactersInStoragePath,
	headerAndTabContainerHeight,
	preventFormFocusScroll,
	getStorageAppAdditionalInfo
};
