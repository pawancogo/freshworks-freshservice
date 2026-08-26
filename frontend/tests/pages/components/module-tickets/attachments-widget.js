import { clickable, create, isVisible, count, hasClass, text, triggerable, collection } from 'ember-cli-page-object';

export default create({
	isMiniAttachmentTableVisible: isVisible('[data-test-id="attachments-widget-body"]'),
	isViewAllButtonVisible: isVisible('[data-test-id="attachments-widget-footer"]'),
	miniAttachmentTableRowsCount: count('[data-test-id="attachments-widget-body"] tbody tr'),
	noAttachmentsInfoVisible: isVisible('[data-test-id="no-attachments"]'),
	clickViewAllButton: clickable('[data-test-id="attachments-widget-footer"] button'),
	totalAttachmentCount: text('[data-test-id="attachments-count"]'),
	isMainAttachmentListVisible: isVisible('[data-test-id="attachments-list-table"] #main-attachments-list'),
	isPaginationNavVisible: isVisible('[data-test-id="results-pagination"] .pagination-nav'),
	isTopPaginationPrevDisabled: hasClass('disabled', '#top-pagination-prev'),
	isTopPaginationNextDisabled: hasClass('disabled', '#top-pagination-next'),
	isPerPageDropdownVisible: isVisible('[data-test-id="per-page-trigger"]'),
	mainAttachmentTableRows: collection('[data-test-id="attachments-list-table"] tbody tr', {
		click: clickable('.file-info-cell .file-name'),
		isStatusIconVisible: isVisible('.attached-by-cell .cursor-pointer'),
		hoverOverStatusIcon: triggerable('mouseenter', '.attached-by-cell .cursor-pointer'),
	}),
	clickTopPaginationPrev: clickable('#top-pagination-prev'),
	clickTopPaginationNext: clickable('#top-pagination-next'),
	clickBottomPaginationPrev: clickable('[data-test-id="previous-btn"]'),
	clickPerPageDropdown: clickable('[data-test-id="per-page-trigger"]'),
	clickPerPage100Option: clickable('[data-test-perpage="100"]'),
	isRestrictedIconVisible: isVisible('[data-test-id="restricted-doc-icon"]'),
	hoverOverRestrictedDocIcon: triggerable('mouseenter', '[data-test-id="restricted-doc-icon"] svg'),
	hoverOverAttachmentDownloadBtn: triggerable('mouseenter', '[data-test-id="attachment-download-link"]'),
	miniAttachmentTableRows: collection('[data-test-id="attachments-widget-body"] tbody tr', {
		attachmentName: text('.file-info-cell span.ellipsis'),
		isStatusIconVisible: isVisible('.attached-by-cell .cursor-pointer'),
		hoverOverStatusIcon: triggerable('mouseenter', '.attached-by-cell .cursor-pointer'),
	}),
	clickFirstAttachment: clickable('[data-test-id="attachments-widget-body"] tbody tr:first-of-type .file-info-cell .file-name'),
	isPreviewContainerVisible: isVisible('.attachment-preview-modal'),
	previewContainerTitle: text('.attachment-preview-modal .attachment-title'),
	attachmentPaginationInfo: text('[data-test-id="attachment-pagination-info"]'),
	isPreviousAttachmentBtnDisabled: hasClass('disabled', '[data-test-id="previous-attachment-btn"]'),
	isNextAttachmentBtnDisabled: hasClass('disabled', '[data-test-id="next-attachment-btn"]'),
	clickPreviousAttachmentBtn: clickable('[data-test-id="previous-attachment-btn"]'),
	clickNextAttachmentBtn: clickable('[data-test-id="next-attachment-btn"]'),
	isSidePanelVisible: isVisible('.attachment-preview-modal main[data-hidden="false"] [data-test-id="attachment-preview-side-panel"]'),
	clickSidePanelCollapse: clickable('[data-test-id="side-panel-collapse-btn"]'),
	sidePanelTitle: text('[data-test-id="attachment-preview-side-panel"] h2'),
	clickLoadPreviousConversations: clickable('[data-test-id="load-older-conversations"]'),
	clickLoadNextConversations: clickable('[data-test-id="load-recent-conversations"]'),
	loadPreviousConversationsText: text('[data-test-id="load-older-conversations"]'),
	loadNextConversationsText: text('[data-test-id="load-recent-conversations"]'),
	isImagePreviewVisible: isVisible('.attachment-preview .image-container'),
	isPdfPreviewVisible: isVisible('.attachment-preview .pdfjs-pdf-viewer-container'),
	isNoPreviewVisible: isVisible('.attachment-preview .no-preview'),
	noPreviewContainerText: text('.attachment-preview .no-preview'),
	clickBackButton: clickable('[data-test-id="attachment-preview-back-btn"]'),
	clickAttachmentPreviewCloseButton: clickable('.attachment-preview-modal [data-test-id="ember-modal-close"]'),
	isFilePreviewLoading: isVisible('.attachment-preview .file-preview .file-loader'),
	clickToggleAttachmentsBtn: clickable('[data-test-id="toggle-attachments-list"]'),
	triggerHiddenInfoClickHereBtn: clickable('[data-test-id="att-table-hidden-info"] button'),
	/**
	 * Visible Tippy content for the storage-upload tooltip (and similar).
	 * Prefers `[data-tippy-root]` because poppers are appended under it in the DOM.
	 */
	tooltipContent: {
		isDescriptor: true,
		get() {
			const tooltipElement =
				document.querySelector('[data-tippy-root] .tippy-box[data-state="visible"] .tippy-content') ||
				document.querySelector('.tippy-box[data-state="visible"] .tippy-content');
			return tooltipElement ? tooltipElement.textContent : '';
		}
	},
	/** `href` of the first link inside the visible upload-status tooltip, if present */
	tooltipStorageLinkHref: {
		isDescriptor: true,
		get() {
			const tooltipElement =
				document.querySelector('[data-tippy-root] .tippy-box[data-state="visible"] .tippy-content') ||
				document.querySelector('.tippy-box[data-state="visible"] .tippy-content');
			const link = tooltipElement?.querySelector('a');
			return link?.getAttribute('href') ?? null;
		}
	},
});
