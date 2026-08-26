import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { htmlSafe } from '@ember/template';
import { unescapeAndSanitize } from 'freshservice/helpers/unescape-and-sanitize';
import { SANITIZE_OPTIONS } from 'freshservice/constants/portal-designer';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import EntityField from 'freshservice/tests/pages/components/module-journey/activity-details/entity-field';
import sinon from 'sinon';

module('Integration | Component | module-journeys/request-details/activity-details/entity-field', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.set('entityType', 'email');
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleJourneys::RequestDetails::ActivityDetails::EntityField 
        @entityType           = {{this.entityType}}
        @field                = {{this.field}}
        @entityData           = {{this.entityData}}
        @attachmentCount      = {{this.attachmentCount}}
        @formattedAttachments = {{this.formattedAttachments}}
      />
    `);
	}

	test('it renders', async function (assert) {
		assert.expect(3);

		const emailSubject = 'Background verification';
		this.setProperties({
			field: { key: 'subject', labelKey: 'fs.common.subject', valueKey: 'emailSubject', isContentField: false },
			entityData: { emailSubject: emailSubject }
		});

		await renderComponent();

		assert.ok(EntityField.isEntityFieldVisible, 'Entity field is present');
		assert.strictEqual(EntityField.label, this.intl.t('fs.common.subject'), 'Correct label is displayed');
		assert.strictEqual(EntityField.value.content, emailSubject, 'Correct field value is displayed');
	});

	test('it sanitizes field value when isContentField is true', async function (assert) {
		const emailBody = "&lt;p &gt;Dear Nick,&lt;/p &gt;&lt;p &gt;I hope this email finds you &lt;b &gt;well &lt;/b &gt;.&lt;/p &gt;&lt;p &gt;We need some more details on top of what you already shared with us in order to complete the background verification process.&lt;/p &gt;&lt;p &gt;&lt;i &gt;Kindly help us with the same.&lt;/i &gt;&lt;/p &gt;&lt;p &gt;&lt;i &gt;&lt;br &gt;&lt;/i &gt;&lt;/p &gt;&lt;p &gt;Thank you &lt;/p &gt;&lt;p &gt;Best Regards,&lt;/p &gt;&lt;p &gt;HR Ops &lt;/p &gt;";
		this.setProperties({
			field: { key: 'body', labelKey: 'fs.common.body', valueKey: 'emailBody', isContentField: true },
			entityData: { emailBody: emailBody }
		});

		await renderComponent();

		assert.equal(EntityField.value.content, htmlSafe(unescapeAndSanitize([emailBody, SANITIZE_OPTIONS])), 'Sanitized field value is displayed');
	});

	test('it does not sanitize field value when isContentField is false', async function (assert) {
		assert.expect(2);

		const sanitizeSpy = sinon.spy(unescapeAndSanitize);
		const emailTo = 'user@example.com';

		this.setProperties({
			field: { key: 'to', labelKey: 'fs.common.to', valueKey: 'emailTo', isContentField: false },
			entityData: { emailTo: emailTo }
		});

		await renderComponent();

		assert.notOk(
			sanitizeSpy.called,
			'Sanitization function is not called when isContentField is false'
		);
		assert.strictEqual(EntityField.value.content, emailTo, 'Unescaped value is displayed');
	});

	test('it renders attachment field without label (label shown in UiComponents::AttachFiles)', async function (assert) {
		assert.expect(3);

		const attachments = [
			{ id: 1, name: 'document.pdf', size: 1024, canonicalPath: '/attachments/1', contentType: 'application/pdf' },
			{ id: 2, name: 'image.png', size: 2048, canonicalPath: '/attachments/2', contentType: 'image/png' }
		];

		this.setProperties({
			field: { key: 'attachments', valueKey: 'emailAttachments', isAttachmentField: true },
			entityData: { emailAttachments: attachments },
			attachmentCount: attachments.length,
			formattedAttachments: attachments
		});

		await renderComponent();

		assert.ok(EntityField.isEntityFieldVisible, 'Entity field is present');
		assert.strictEqual(EntityField.label.trim(), '', 'Attachment label is not rendered (label is shown in AttachFiles)');
		assert.ok(EntityField.isAttachmentContainerVisible, 'Attachment container is visible');
	});

	test('it renders correct number of attachment files', async function (assert) {
		const attachments = [
			{ id: 1, name: 'document.pdf', size: 1024, canonicalPath: '/attachments/1', contentType: 'application/pdf' },
			{ id: 2, name: 'image.png', size: 2048, canonicalPath: '/attachments/2', contentType: 'image/png' }
		];

		this.setProperties({
			field: { key: 'attachments', valueKey: 'emailAttachments', isAttachmentField: true },
			entityData: { emailAttachments: attachments },
			attachmentCount: attachments.length,
			formattedAttachments: attachments
		});

		await renderComponent();

		assert.equal(EntityField.attachmentFiles.length, attachments.length, 'Correct number of attachments are rendered');
	});

	test('it does not render attachment container when no attachments are present', async function (assert) {
		assert.expect(2);

		this.setProperties({
			field: { key: 'attachments', valueKey: 'emailAttachments', isAttachmentField: true },
			entityData: { emailAttachments: [] },
			attachmentCount: 0,
			formattedAttachments: []
		});

		await renderComponent();

		assert.ok(EntityField.isEntityFieldVisible, 'Entity field is present');

		assert.notOk(EntityField.isAttachmentContainerVisible, 'Attachment container is not visible when no attachments');
	});

	test('it does not render label for attachment field (label shown in AttachFiles)', async function (assert) {
		assert.expect(1);

		const attachments = [
			{ id: 1, name: 'document.pdf', size: 1024, canonicalPath: '/attachments/1', contentType: 'application/pdf' }
		];

		this.setProperties({
			field: { key: 'attachments', valueKey: 'emailAttachments', isAttachmentField: true },
			entityData: { emailAttachments: attachments },
			attachmentCount: 1,
			formattedAttachments: attachments
		});

		await renderComponent();

		assert.strictEqual(EntityField.label.trim(), '', 'Label is not displayed for attachment field (shown in AttachFiles)');
	});

});
