import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setProperties } from '@ember/object';
import { render, settled, waitUntil } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';
import AttachmentsWidget from 'freshservice/tests/pages/components/module-tickets/attachments-widget';

async function createProps() {
	const ticket = await this.server.create('ticket', { type: 'Service Request', status: 1, source: 2, priority: 2 });
	setProperties(this, {
		ticketModel: ticket,
		canShowMkpTicketAttachment: true,
		attachmentListState: { refresh: true },
		context: null,
		attachment: null
	});
}

async function renderComponent() {
	await render(hbs`
		<ModuleTickets::Details::AttachmentsWidget
			@ticketModel                = {{this.ticketModel}}
			@context                    = {{this.previewAttachmentContext}}
			@attachment                 = {{this.attachment}}
			@attachmentListState        = {{this.attachmentListState}}
			@canShowMkpTicketAttachment = {{this.canShowMkpTicketAttachment}}
		/>
	`);
}

module('Integration | Component | module-tickets/details/attachments-widget', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount({
			temp_features: ['esm_doc_list_view']
		});
		stubCurrentUser(PLAY_GOD_USER);
		await createProps.call(this);
		this.store = this.owner.lookup('service:store');
		this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		this.server.getAllAttachments = true;
		this.totalAttachments = 0;
	});

	hooks.beforeEach(function () {
		this.server.schema.attachments.all().destroy();
	});

	test('Mini Attachment table with 2 attachmets', async function (assert) {
		assert.expect(3);
		this.totalAttachments = 2;
		await this.server.createList('attachment', this.totalAttachments, { parent_id: this.ticketModel.id });
		await renderComponent();
		assert.ok(AttachmentsWidget.isMiniAttachmentTableVisible, 'Mini attachment table is visible');
		assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, this.totalAttachments, 'Mini attachment table has 2 attachmets');
		assert.notOk(AttachmentsWidget.isViewAllButtonVisible, 'View all button is not visible');
	});

	test('Mini Attachment table without any attachments', async function (assert) {
		assert.expect(2);
		this.totalAttachments = 0;
		await renderComponent();
		assert.ok(AttachmentsWidget.noAttachmentsInfoVisible, 'No attachments info is visible');
		assert.notOk(AttachmentsWidget.isViewAllButtonVisible, 'View all button is not visible');
	});

	test('Main Attachment table with 5 attachments', async function (assert) {
		assert.expect(9);
		this.totalAttachments = 5;
		await this.server.createList('attachment', this.totalAttachments, { parent_id: this.ticketModel.id });
		await renderComponent();
		assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, 3, 'Mini attachment table has 3 attachments');
		assert.equal(AttachmentsWidget.totalAttachmentCount, this.totalAttachments.toString(), 'Total attachment count is 5');
		assert.ok(AttachmentsWidget.isViewAllButtonVisible, 'View all button is visible');
		await AttachmentsWidget.clickViewAllButton();
		assert.ok(AttachmentsWidget.isMainAttachmentListVisible, 'Main attachment list is visible');
		assert.notOk(AttachmentsWidget.isPaginationNavVisible, 'Pagination nav is not visible');
		assert.ok(AttachmentsWidget.isTopPaginationPrevDisabled, 'Top pagination prev is disabled');
		assert.ok(AttachmentsWidget.isTopPaginationNextDisabled, 'Top pagination next is disabled');
		assert.ok(AttachmentsWidget.isPerPageDropdownVisible, 'Per page dropdown is visible');
		assert.equal(AttachmentsWidget.mainAttachmentTableRows.length, this.totalAttachments, 'Main attachment table has 5 attachments');
	});

	test('Main Attachment table with 50 attachments', async function (assert) {
		assert.expect(6);
		this.totalAttachments = 50;
		await this.server.createList('attachment', this.totalAttachments, { parent_id: this.ticketModel.id });
		await renderComponent();
		await AttachmentsWidget.clickViewAllButton();
		assert.ok(AttachmentsWidget.isPaginationNavVisible, 'Pagination nav is visible');
		assert.equal(AttachmentsWidget.mainAttachmentTableRows.length, 30, 'Main attachment table has 30 attachments in page 1');
		await AttachmentsWidget.clickTopPaginationNext();
		assert.equal(AttachmentsWidget.mainAttachmentTableRows.length, 20, 'Main attachment table has 20 attachments in page 2');
		await AttachmentsWidget.clickBottomPaginationPrev();
		assert.equal(AttachmentsWidget.mainAttachmentTableRows.length, 30, 'Main attachment table has 30 attachments in page 1');
		await AttachmentsWidget.clickPerPageDropdown();
		await AttachmentsWidget.clickPerPage100Option();
		assert.equal(AttachmentsWidget.mainAttachmentTableRows.length, 50, 'Main attachment table has 50 attachments in page 1');
		assert.notOk(AttachmentsWidget.isPaginationNavVisible, 'Pagination nav is not visible');
	});

	test('Restricted attachments should have lock icon with toooltip and validate downlod icon tooltip', async function (assert) {
		assert.expect(3);
		await this.server.createList('attachment', 1, { parent_id: this.ticketModel.id, content_type: 'application/pdf', is_restricted: true });
		await renderComponent();
		assert.ok(AttachmentsWidget.isRestrictedIconVisible, 'Restricted icon is visible');
		await AttachmentsWidget.hoverOverRestrictedDocIcon();

		const isRestrictedDocIconTooltipVisible = document.querySelector('[data-tippy-root] .tippy-content');
		assert.ok(
			isRestrictedDocIconTooltipVisible,
			'should show tooltip'
		);

		// Clear existing tooltips before checking if downvote tooltip is hidden
		const existingTooltips = document.querySelectorAll('[data-tippy-root]');
		existingTooltips.forEach(tooltip => tooltip.remove());

		await AttachmentsWidget.hoverOverAttachmentDownloadBtn();

		const isAttachmentDownloadBtnTooltipVisible = document.querySelector('[data-tippy-root] .tippy-content');
		assert.ok(
			isAttachmentDownloadBtnTooltipVisible,
			'should show download button tooltip'
		);
	});

	test('Should show attachment preview on clicking the attachment from mini attachment list', async function (assert) {
		assert.expect(1);
		await this.server.create('attachment', { parent_id: this.ticketModel.id, content_type: 'image/jpeg', has_access: true });
		await renderComponent();
		await AttachmentsWidget.clickFirstAttachment();
		assert.ok(AttachmentsWidget.isPreviewContainerVisible, 'Attachment preview is visible');
	});

	test('Should show attachment preview on clicking the attachment from main attachment table', async function (assert) {
		assert.expect(2);
		this.totalAttachments = 5;
		await this.server.createList('attachment', this.totalAttachments, { parent_id: this.ticketModel.id });
		await renderComponent();
		await AttachmentsWidget.clickViewAllButton();
		assert.ok(AttachmentsWidget.isMainAttachmentListVisible, 'Main attachment list is visible');
		await AttachmentsWidget.mainAttachmentTableRows.objectAt(0).click();
		assert.ok(AttachmentsWidget.isPreviewContainerVisible, 'Attachment preview is visible');
	});

	test('Should close both the main attachments list and the preview when close button is clicked from attachment preview', async function (assert) {
		assert.expect(4);
		this.totalAttachments = 5;
		await this.server.createList('attachment', this.totalAttachments, { parent_id: this.ticketModel.id });
		await renderComponent();
		await AttachmentsWidget.clickViewAllButton();
		assert.ok(AttachmentsWidget.isMainAttachmentListVisible, 'Main attachment list is visible');
		await AttachmentsWidget.mainAttachmentTableRows.objectAt(0).click();
		assert.ok(AttachmentsWidget.isPreviewContainerVisible, 'Attachment preview is visible');
		await AttachmentsWidget.clickAttachmentPreviewCloseButton();
		assert.notOk(AttachmentsWidget.isPreviewContainerVisible, 'Attachment preview is not visible');
		assert.notOk(AttachmentsWidget.isMainAttachmentListVisible, 'Main attachment list is not visible');
	});

	test('Should close attachment preview when back button is clicked from attachment preview', async function (assert) {
		assert.expect(4);
		this.totalAttachments = 5;
		await this.server.createList('attachment', this.totalAttachments, { parent_id: this.ticketModel.id });
		await renderComponent();
		await AttachmentsWidget.clickViewAllButton();
		assert.ok(AttachmentsWidget.isMainAttachmentListVisible, 'Main attachment list is visible');
		await AttachmentsWidget.mainAttachmentTableRows.objectAt(0).click();
		assert.ok(AttachmentsWidget.isPreviewContainerVisible, 'Attachment preview is visible');
		await AttachmentsWidget.clickBackButton();
		assert.notOk(AttachmentsWidget.isPreviewContainerVisible, 'Attachment preview is not visible');
		assert.ok(AttachmentsWidget.isMainAttachmentListVisible, 'Main attachment list is still visible');
	});

	test('Should show/hide attachments based on mkp interface properties', async function (assert) {
		assert.expect(3);
		this.server.getAllAttachments = false;
		this.totalAttachments = 2;
		await this.server.createList('attachment', this.totalAttachments, { parent_id: this.ticketModel.id, attachable_type: 'Helpdesk::Ticket' });
		await renderComponent();
		assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, this.totalAttachments, 'Mini attachment table has 2 attachments');
		this.set('canShowMkpTicketAttachment', false);
		await settled();
		assert.ok(AttachmentsWidget.noAttachmentsInfoVisible, 'No attachments info is visible');
		await AttachmentsWidget.clickToggleAttachmentsBtn();
		this.set('canShowMkpTicketAttachment', true);
		await settled();
		await AttachmentsWidget.clickToggleAttachmentsBtn();
		assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, this.totalAttachments, 'Mini attachment table has 2 attachments');
	});

	test('Should show flash message on eval_sr_rule api failure', async function (assert) {
		assert.expect(1);
		this.server.get('/api/_/tickets/:id/eval-sr-rule', {}, 500);
		const dangerToasterSpy = spyFlashMessage('danger');
		await createProps.call(this);
		await renderComponent();
		assert.ok(
			dangerToasterSpy.calledWith(
				this.intl.t('fs.errors.something_went_wrong')
			),
			'Error message is displayed'
		);
	});

	test('Should show flash message on attachment list api failure', async function (assert) {
		assert.expect(1);
		this.server.get('/api/_/tickets/:id/linked-attachments', {}, 500);
		const dangerToasterSpy = spyFlashMessage('danger');
		await createProps.call(this);
		await renderComponent();
		assert.ok(
			dangerToasterSpy.calledWith(
				this.intl.t('fs.errors.something_went_wrong')
			),
			'Error message is displayed'
		);
	});

	test('Mini Attachment table in collapsed and Expanded state', async function (assert) {
		assert.expect(4);
		this.totalAttachments = 2;
		await this.server.createList('attachment', this.totalAttachments, { parent_id: this.ticketModel.id });
		await renderComponent();
		assert.ok(AttachmentsWidget.isMiniAttachmentTableVisible, 'Mini attachment table is visible');
		await AttachmentsWidget.clickToggleAttachmentsBtn();
		assert.notOk(AttachmentsWidget.isMiniAttachmentTableVisible, 'Mini attachment table is invisible');
		await AttachmentsWidget.clickToggleAttachmentsBtn();
		assert.ok(AttachmentsWidget.isMiniAttachmentTableVisible, 'Mini attachment table is visible');
		assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, this.totalAttachments, 'Mini attachment table has 2 attachmets');
	});

	test('Should show success status icon when app is enabled and upload succeeds', async function (assert) {
		assert.expect(2);

		await this.server.create('attachment', {
			parent_id: this.ticketModel.id,
			storage_meta: {
				storage_status: 'upload_success',
				actual_storage_path: 'https://contoso.sharepoint.com/sites/Employee/Documents/Reports/Q4.pdf',
				storage_app_id: 697728
			}
		});
		await renderComponent();
		assert.ok(
			AttachmentsWidget.miniAttachmentTableRows.objectAt(0).isStatusIconVisible,
			'Status icon should be visible for upload success'
		);

		await AttachmentsWidget.miniAttachmentTableRows.objectAt(0).hoverOverStatusIcon();

		const tooltipContent = AttachmentsWidget.tooltipContent || []
		assert.ok(
			tooltipContent.includes('fs.module_admin.document_templates.storage_configuration.upload_status.success'),
			'Tooltip should contain success message translation key'
		);
	});

	test('[test-id: 61821478] Should show warning icon when upload fails with generic error', async function (assert) {
		assert.expect(2);

		await this.server.create('attachment', {
			parent_id: this.ticketModel.id,
			storage_meta: {
				storage_status: 'upload_failed',
				error_code: 'STORAGE_ERROR_001',
				storage_app_id: 697728
			}
		});
		await renderComponent();

		assert.ok(
			AttachmentsWidget.miniAttachmentTableRows.objectAt(0).isStatusIconVisible,
			'Status icon should be visible for upload failed'
		);

		await AttachmentsWidget.miniAttachmentTableRows.objectAt(0).hoverOverStatusIcon();

		const tooltipContent = AttachmentsWidget.tooltipContent || []
		assert.ok(
			tooltipContent.includes('fs.module_admin.document_templates.storage_configuration.upload_status.failure'),
			'Tooltip should contain failure message translation key'
		);
	});

	test('[test-id: 61821479] Should show warning icon when upload fails with STORAGE_APP_DISABLED error', async function (assert) {
		assert.expect(2);

		await this.server.create('attachment', {
			parent_id: this.ticketModel.id,
			storage_meta: {
				storage_status: 'upload_failed',
				error_code: 'STORAGE_APP_DISABLED',
				storage_app_id: 697728
			}
		});
		await renderComponent();

		assert.ok(
			AttachmentsWidget.miniAttachmentTableRows.objectAt(0).isStatusIconVisible,
			'Status icon should be visible for STORAGE_APP_DISABLED error'
		);

		await AttachmentsWidget.miniAttachmentTableRows.objectAt(0).hoverOverStatusIcon();

		const tooltipContent = AttachmentsWidget.tooltipContent || []
		assert.ok(
			tooltipContent.includes('fs.module_admin.document_templates.storage_configuration.app_disabled_failure'),
			'Should display tooltip with app_disabled_failure translation key'
		);
	});

	test('[test-id: 61821504] Should show disabled icon when storage app is disabled with upload success', async function (assert) {
		assert.expect(2);

		this.server.disableStorageApp = true;

		await this.server.create('attachment', {
			parent_id: this.ticketModel.id,
			storage_meta: {
				storage_status: 'upload_success',
				actual_storage_path: 'https://contoso.sharepoint.com/sites/Employee/Documents/Reports/Q4.pdf',
				storage_app_id: 697728
			}
		});
		await renderComponent();

		assert.ok(
			AttachmentsWidget.miniAttachmentTableRows.objectAt(0).isStatusIconVisible,
			'Status icon should be visible for disabled app with success status'
		);

		await AttachmentsWidget.miniAttachmentTableRows.objectAt(0).hoverOverStatusIcon();

		const tooltipContent = AttachmentsWidget.tooltipContent || []
		assert.ok(
			tooltipContent.includes('fs.module_admin.document_templates.esign_provider_disabled'),
			'Should display tooltip with esign_provider_disabled translation key'
		);
	});

	test('[test-id: 61821519] Should show warning icon when storage app is disabled without success status', async function (assert) {
		assert.expect(3);

		this.server.disableStorageApp = true;

		await this.server.create('attachment', {
			parent_id: this.ticketModel.id,
			storage_meta: {
				storage_status: 'upload_failed',
				error_code: 'STORAGE_ERROR_001',
				storage_app_id: 697728
			}
		});
		await renderComponent();

		assert.ok(
			AttachmentsWidget.miniAttachmentTableRows.objectAt(0).isStatusIconVisible,
			'Status icon should be visible for disabled app with non-success status'
		);

		assert.dom('.disabled-storage-app-tooltip').exists('Should have disabled-storage-app-tooltip wrapper class');

		await AttachmentsWidget.miniAttachmentTableRows.objectAt(0).hoverOverStatusIcon();

		const tooltipContent = AttachmentsWidget.tooltipContent || []
		assert.ok(
			tooltipContent.includes('fs.module_admin.document_templates.esign_provider_disabled'),
			'Should display tooltip with esign_provider_disabled translation key'
		);
	});

	test('Should not show status icon when storageApp, storageMeta, status, or appName is null', async function (assert) {
		assert.expect(4);

		// Test case 1: attachment without storage_meta (storageMeta is null/undefined)
		await this.server.create('attachment', {
			parent_id: this.ticketModel.id,
		});
		await renderComponent();

		assert.notOk(
			AttachmentsWidget.miniAttachmentTableRows.objectAt(0).isStatusIconVisible,
			'Status icon should not be visible when storageMeta is missing (!storageMeta check)'
		);

		// Clean up for next test
		this.server.schema.attachments.all().destroy();

		// Test case 2: storage_status is null or undefined
		await this.server.create('attachment', {
			parent_id: this.ticketModel.id,
			storage_meta: {
				storage_status: null,
				storage_app_id: 697728
			}
		});
		await renderComponent();

		assert.notOk(
			AttachmentsWidget.miniAttachmentTableRows.objectAt(0).isStatusIconVisible,
			'Status icon should not be visible when storage_status is explicitly null (!status check)'
		);

		// Clean up for next test
		this.server.schema.attachments.all().destroy();

		// Test case 3: status has a value that doesn't match any condition (returns null at line 72)
		await this.server.create('attachment', {
			parent_id: this.ticketModel.id,
			storage_meta: {
				storage_status: 'upload_in_progress',
				storage_app_id: 697728
			}
		});
		await renderComponent();

		assert.notOk(
			AttachmentsWidget.miniAttachmentTableRows.objectAt(0).isStatusIconVisible,
			'Status icon should not be visible when storage_status is unrecognized (line 72 return null)'
		);

		// Clean up for next test
		this.server.schema.attachments.all().destroy();

		// Test case 4: attachment with storage_meta but no storage_app_id (storageApp won't be sideloaded)
		await this.server.create('attachment', {
			parent_id: this.ticketModel.id,
			storage_meta: {
				storage_status: 'upload_success'
				// No storage_app_id, so no storageApp will be sideloaded
			}
		});
		await renderComponent();

		assert.notOk(
			AttachmentsWidget.miniAttachmentTableRows.objectAt(0).isStatusIconVisible,
			'Status icon should not be visible when storageApp is not sideloaded (!storageApp check)'
		);
	});

	test('[test-id: 61821515] Restricted document with storage upload success shows lock icon and success status icon', async function (assert) {
		assert.expect(4);
		const driveFileUrl = 'https://drive.google.com/file/d/abc123/view';
		await this.server.create('attachment', {
			parent_id: this.ticketModel.id,
			content_type: 'application/pdf',
			name: 'restricted-policy.pdf',
			is_restricted: true,
			has_access: true,
			storage_meta: {
				storage_status: 'upload_success',
				actual_storage_path: driveFileUrl,
				storage_app_id: 697728
			}
		});
		await renderComponent();

		assert.ok(AttachmentsWidget.isRestrictedIconVisible, 'Restricted lock icon is visible');
		assert.ok(
			AttachmentsWidget.miniAttachmentTableRows.objectAt(0).isStatusIconVisible,
			'Storage upload success status icon is visible alongside restricted document'
		);
		assert
			.dom('[data-test-id="attachments-widget-body"] tbody tr [data-test-id="attachment-download-link"]')
			.doesNotHaveClass('disabled', 'Viewer with access keeps a non-disabled download control');

		await AttachmentsWidget.miniAttachmentTableRows.objectAt(0).hoverOverStatusIcon();

		await waitUntil(
			() => {
				const text = AttachmentsWidget.tooltipContent;
				const href = AttachmentsWidget.tooltipStorageLinkHref;
				return Boolean(text?.trim()) && (Boolean(href) || text.includes('drive.google.com'));
			},
			{ timeout: 3000 }
		);

		const href = AttachmentsWidget.tooltipStorageLinkHref;
		const text = AttachmentsWidget.tooltipContent;
		const exposesDriveLocation =
			href === driveFileUrl || text.includes(driveFileUrl) || text.includes('drive.google.com');
		assert.ok(
			exposesDriveLocation,
			'Success tooltip for a viewer with access still exposes the storage location (link or text)'
		);
	});

	test('[test-id: 61821516] Restricted document upload success without view access shows generic uploaded-to tooltip and disabled download', async function (assert) {
		assert.expect(5);
		const driveFileUrl = 'https://drive.google.com/file/d/xyz789/view';
		await this.server.create('attachment', {
			parent_id: this.ticketModel.id,
			content_type: 'application/pdf',
			name: 'restricted-no-access.pdf',
			is_restricted: true,
			has_access: false,
			storage_meta: {
				storage_status: 'upload_success',
				actual_storage_path: driveFileUrl,
				storage_app_id: 697728
			}
		});
		await renderComponent();

		assert.ok(AttachmentsWidget.isRestrictedIconVisible, 'Restricted lock icon is visible');
		assert.ok(
			AttachmentsWidget.miniAttachmentTableRows.objectAt(0).isStatusIconVisible,
			'Upload success status icon is still shown when the user lacks document view access'
		);
		assert
			.dom('[data-test-id="attachments-widget-body"] tbody tr [data-test-id="attachment-download-link"]')
			.hasClass('disabled', 'Download is disabled when the user lacks access');

		await AttachmentsWidget.miniAttachmentTableRows.objectAt(0).hoverOverStatusIcon();

		await waitUntil(() => Boolean(AttachmentsWidget.tooltipContent?.trim()), { timeout: 3000 });

		assert.strictEqual(
			AttachmentsWidget.tooltipStorageLinkHref,
			null,
			'No-view tooltip does not include a link to the storage file URL'
		);
		assert.notOk(
			AttachmentsWidget.tooltipContent.includes(driveFileUrl),
			'Drive file URL is not surfaced in tooltip text for users without access'
		);
	});

	test('[test-id: 61821529] Generated document PDF appears in attachment list with storage upload success icon', async function (assert) {
		assert.expect(2);
		const generatedName = 'Employee_Onboarding_SR-7_20250413.pdf';
		await this.server.create('attachment', {
			parent_id: this.ticketModel.id,
			content_type: 'application/pdf',
			name: generatedName,
			storage_meta: {
				storage_status: 'upload_success',
				actual_storage_path: 'https://contoso.sharepoint.com/sites/HR/Documents/generated.pdf',
				storage_app_id: 697728
			}
		});
		await renderComponent();

		assert.strictEqual(
			AttachmentsWidget.miniAttachmentTableRows.objectAt(0).attachmentName,
			'Employee_Onboarding_SR-7_20250413.',
			'Auto-style PDF name is shown in the mini attachment table (name before extension)'
		);
		assert.ok(
			AttachmentsWidget.miniAttachmentTableRows.objectAt(0).isStatusIconVisible,
			'Success status icon is shown for generated document with storage meta'
		);
	});

	module('Document storage upload status (Google Drive)', function (gdHooks) {
		gdHooks.beforeEach(function () {
			this.server.storageAppsBothInstalled = true;
			this.store.unloadAll('storage-app');
			const attachmentsWidgetSvc = this.owner.lookup('service:attachments-widget');
			attachmentsWidgetSvc.storageApps = null;
		});

		gdHooks.afterEach(function () {
			this.server.storageAppsBothInstalled = false;
			this.store.unloadAll('storage-app');
			const attachmentsWidgetSvc = this.owner.lookup('service:attachments-widget');
			attachmentsWidgetSvc.storageApps = null;
		});

		test.skip('Google Drive upload success tooltip includes HTTPS Drive file link', async function (assert) {
			assert.expect(2);
			const driveFileUrl = 'https://drive.google.com/file/d/1AbCdEfGhIjKlMnOp/view?usp=sharing';
			await this.server.create('attachment', {
				parent_id: this.ticketModel.id,
				content_type: 'application/pdf',
				name: 'gdrive-doc.pdf',
				storage_meta: {
					storage_status: 'upload_success',
					actual_storage_path: driveFileUrl,
					storage_app_id: 697729
				}
			});
			await renderComponent();

			assert.ok(
				AttachmentsWidget.miniAttachmentTableRows.objectAt(0).isStatusIconVisible,
				'Success status icon is visible for Google Drive upload'
			);

			await AttachmentsWidget.miniAttachmentTableRows.objectAt(0).hoverOverStatusIcon();

			await waitUntil(
				() => {
					const text = AttachmentsWidget.tooltipContent;
					const href = AttachmentsWidget.tooltipStorageLinkHref;
					return Boolean(text?.trim()) && (Boolean(href) || text.includes('drive.google.com'));
				},
				{ timeout: 3000 }
			);

			const href = AttachmentsWidget.tooltipStorageLinkHref;
			const text = AttachmentsWidget.tooltipContent;
			const exposesDriveLocation =
				href === driveFileUrl || text.includes(driveFileUrl) || text.includes('drive.google.com');
			assert.ok(exposesDriveLocation, 'Tooltip exposes the Google Drive location (link href or visible text)');
		});

		test.skip('Shared Drive folder URL is exposed in success tooltip link', async function (assert) {
			assert.expect(2);
			const folderUrl = 'https://drive.google.com/drive/folders/0Abc_DefGhIjKlMnOpQrStUv';
			await this.server.create('attachment', {
				parent_id: this.ticketModel.id,
				content_type: 'application/pdf',
				name: 'shared-drive-doc.pdf',
				storage_meta: {
					storage_status: 'upload_success',
					actual_storage_path: folderUrl,
					storage_app_id: 697729
				}
			});
			await renderComponent();

			assert.ok(AttachmentsWidget.miniAttachmentTableRows.objectAt(0).isStatusIconVisible);

			await AttachmentsWidget.miniAttachmentTableRows.objectAt(0).hoverOverStatusIcon();

			await waitUntil(
				() => {
					const text = AttachmentsWidget.tooltipContent;
					const href = AttachmentsWidget.tooltipStorageLinkHref;
					return Boolean(text?.trim()) && (Boolean(href) || text.includes('drive.google.com'));
				},
				{ timeout: 3000 }
			);

			const href = AttachmentsWidget.tooltipStorageLinkHref;
			const text = AttachmentsWidget.tooltipContent;
			const folderInHref = Boolean(href?.includes('drive.google.com/drive/folders/'));
			const folderInText =
				text.includes('drive.google.com/drive/folders/') || text.includes(folderUrl);
			const exposesFolderLocation = folderInHref || folderInText;
			assert.ok(exposesFolderLocation, 'Tooltip exposes Shared Drive folder location via link or text');
		});
	});

});

