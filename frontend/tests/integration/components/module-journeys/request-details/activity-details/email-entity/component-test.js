import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { htmlSafe } from '@ember/template';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import EmailEntity from 'freshservice/tests/pages/components/module-journey/activity-details/email-entity';
import { unescapeAndSanitize } from 'freshservice/helpers/unescape-and-sanitize';
import { SANITIZE_OPTIONS } from 'freshservice/constants/portal-designer';

module('Integration | Component | module-journeys/request-details/activity-details/email-entity', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
	});

	hooks.afterEach(async function () {
		await this.store.unloadAll();
		this.owner.destroy('service:store');
	});

	async function renderComponent(_this) {
		const activityJson = _this.server.create('journey-request-activity', 'withEmailData');
		_this.store.pushPayload({ 'journey-request-activity': activityJson });
		_this.activity = _this.store.peekRecord('journey-request-activity', activityJson.id);

		await render(hbs`
			<ModuleJourneys::RequestDetails::ActivityDetails::EmailEntity
				@entityData = {{this.activity.data}}
			/>`);
	}

	test('it renders the email entity with all fields', async function (assert) {
		assert.expect(11);
		await renderComponent(this);

		assert.equal(EmailEntity.emailHeading, this.intl.t('fs.journeys.journey_requests.activity_type.email'), 'Email heading is as expected');

		assert.ok(EmailEntity.isEmailFromLabelVisible, 'Email From label is visible');

		assert.equal(EmailEntity.emailFromValue, this.activity.data.emailFrom, 'Email From value is correct');

		assert.ok(EmailEntity.isEmailToLabelVisible, 'Email To label is visible');

		assert.equal(EmailEntity.emailToValue, this.activity.data.emailTo, 'Email To value is correct');

		assert.ok(EmailEntity.isEmailCCLabelVisible, 'Email CC label is visible');

		assert.equal(EmailEntity.emailCCValue, this.activity.data.emailCc, 'Email CC value is correct');

		assert.ok(EmailEntity.isEmailSubjectLabelVisible, 'Email Subject label is visible');

		assert.equal(EmailEntity.emailSubjectValue, this.activity.data.emailSubject, 'Email Subject value is correct');

		assert.ok(EmailEntity.isEmailBodyLabelVisible, 'Email Body label is present');

		assert.equal(EmailEntity.emailBodyValue.content, htmlSafe(unescapeAndSanitize([this.activity.data.emailBody, SANITIZE_OPTIONS])), 'Email body is rendered as sanitized HTML');
	});

	test('it renders attachments section without redundant label (label shown in AttachFiles)', async function (assert) {
		assert.expect(3);
		await renderComponent(this);

		const attachmentCount = this.activity.data.emailAttachments.length;

		assert.strictEqual(EmailEntity.emailAttachmentsLabel.trim(), '', 'Attachments label is not displayed in entity-field (shown in AttachFiles)');
		assert.ok(EmailEntity.isEmailAttachmentsValueVisible, 'Attachments container is visible');
		assert.equal(EmailEntity.attachmentFiles.length, attachmentCount, 'Correct number of attachment files are rendered');
	});

	test('it renders attachment file names and sizes correctly', async function (assert) {
		await renderComponent(this);

		const attachments = this.activity.data.emailAttachments;
		assert.expect(attachments.length * 2);

		attachments.forEach((attachment, index) => {
			assert.ok(EmailEntity.attachmentFiles[index].fileName.includes(attachment.name), `Attachment ${index + 1} name is displayed`);

			assert.ok(EmailEntity.attachmentFiles[index].fileSize, `Attachment ${index + 1} size is displayed`);
		});
	});

	test('it does not render attachments section when no attachments are present', async function (assert) {
		assert.expect(1);

		const activityJson = this.server.create('journey-request-activity', 'withEmailData');
		activityJson.data.email_attachments = [];
		this.store.pushPayload({ 'journey-request-activity': activityJson });
		this.activity = this.store.peekRecord('journey-request-activity', activityJson.id);

		await render(hbs`
			<ModuleJourneys::RequestDetails::ActivityDetails::EmailEntity
				@entityData = {{this.activity.data}}
			/>`);

		assert.notOk(EmailEntity.isEmailAttachmentsValueVisible, 'Attachments container is not visible when there are no attachments');
	});

});
