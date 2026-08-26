import { create, isVisible, clickable, collection, attribute, text, hasClass, is } from 'ember-cli-page-object';

export default create({
	isReceiveItemsBtnVisible: isVisible('[data-test-id=po-receive-btn]'),
	isReceiveItemsBtnDisabled: is(':disabled', '[data-test-id=po-receive-btn]'),
	isAddToInventoryBtnVisible: isVisible('[data-test-id=po-ati-btn]'),
	isAddToInventoryBtnDisabled: is(':disabled', '[data-test-id=po-ati-btn]'),
	isDownloadPdfBtnVisible: isVisible('[data-test-id=po-download-pdf]'),
	isDownloadPdfBtnDisabled: is(':disabled', '[data-test-id=po-download-pdf]'),
	actionDropdown: isVisible('[data-test-id=po-action-dd]'),
	openActionDropdown: clickable('[data-test-id=po-action-dd] .ember-basic-dropdown-trigger'),
	actionDropdownOptions: collection('[data-test-id=po-action-dd] .basic-dropdown-item'),
	
	// D42-specific selectors
	isD42ActionsDropdownVisible: isVisible('[data-test-id=po-actions-dd]'),
	isD42ActionsDropdownDisabled: hasClass('disabled', '[data-test-id=actions-btn-trigger]'),
	openD42ActionsDropdown: clickable('[data-test-id=po-actions-dd] .ember-basic-dropdown-trigger'),
	d42ActionsDropdownOptions: collection('[data-test-id=po-actions-dd-item]'),
	async clickD42ActionOption(actionKey) {
		// Get all dropdown option elements
		const options = this.d42ActionsDropdownOptions;
		
		// Find the option that matches the action key based on text content
		const actionLabels = {
			'receive_items': 'Receive items',
			'associate_items': 'Associate items'
		};
		
		const targetLabel = actionLabels[actionKey];
		if (targetLabel) {
			// Find the option with matching text and click it
			for (let i = 0; i < options.length; i++) {
				if (options[i].text.includes(targetLabel)) {
					await options[i].click();
					return;
				}
			}
		}
		
		// Fallback: click the first option if no match found
		if (options.length > 0) {
			await options[0].click();
		}
	},
	isD42StatusDropdownVisible: isVisible('[data-test-id=po-status-dd]'),
	isD42ReceiveFlowModalVisible: isVisible('[data-test-id=po-receive-table]'),
	closeD42ReceiveFlowModal: clickable('[data-test-id=ember-modal-close]'),
	poName: text('[data-test-id=po-name]'),
	poCreatedInfo: text('[data-test-id=po-created-info]'),
	clickUsername: clickable('[data-test-id=po-created-by]'),
	isStatusDropdownVisible: isVisible('[data-test-id=po-status-dd]'),
	isStatusDropdownDisabled: attribute('aria-disabled', '[data-test-id=po-status-dd] .ember-basic-dropdown-trigger'),
	readOnlyStatus: text('[data-test-id=readonly-status]'),
	selectedStatus: text('[data-test-id=po-status-dd-trigger]'),
	openStatusDropdown: clickable('[data-test-id=po-status-dd] .ember-basic-dropdown-trigger'),
	statusOptions: collection('[data-test-id=po-status-dd-item]'),
	workspaceLabel: text('[data-test-id=po-workspace-label]'),
	workspaceName: text('[data-test-id=po-workspace-name]'),
	clickVendorName: clickable('[data-test-id=po-vendor-field]'),
	isOverviewTabActive: hasClass('active', '[data-test-id=po-overview-tab]'),
	poDetailsTitle: text('[data-test-id=po-details-title]'),
	fieldDetails: collection('.po-field-details', {
		labels: text('.field-label', { multiple: true }),
		values: text('.field-value', { multiple: true }),
	}),
	itemTableHeaders: collection('[data-test-id=po-items-table] .lt-head .lt-column'),
	itemTableRows: collection('[data-test-id=po-items-table] .lt-row', {
		cells: collection('.lt-cell'),
	}),
	receivedVsOrderedCellValue: text('[data-test-id=po-received-vs-ordered]', { multiple: true }),
	pendingCelValue: text('[data-test-id=po-pending-value]', { multiple: true }),
	itemsAmountSummary: collection('[data-test-id^=pd-item-]', {
		label: text('[data-test-id^=pd-label-]'),
		value: text('[data-test-id^=pd-content-]'),
	}),
	deletePoModal: {
		scope: '.delete-po-modal',
		title: text('#modal-title'),
		body: text('[data-test-id=ui-modal-body]'),
		clickDelete: clickable('[data-test-id=modal-submit]'),
	},
	closePOModal: {
		scope: '.close-po-modal',
		title: text('#modal-title'),
		body: text('[data-test-id=ui-modal-body]'),
		clickClose: clickable('[data-test-id=modal-submit]'),
	},
	poWorkspaceModal: {
		scope: '.po-move-workspace-modal',
		title: text('#modal-title'),
		isWorkspaceDropdownVisible: isVisible('[data-test-field-name=workspaceId]'),
		clickMoveWorkspaceBtn: clickable('[data-test-id=move-workspace-button]'),
	},
});
