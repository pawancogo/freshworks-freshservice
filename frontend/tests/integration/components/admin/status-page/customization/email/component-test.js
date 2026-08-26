import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { htmlSafe } from '@ember/template';
import faker from 'faker';
import { t } from 'ember-intl/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";
import Response from 'ember-cli-mirage/response';

import { getSinonContext, setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import EMAIL from 'freshservice/tests/pages/components/admin/status-page/customization/email';
import { setupRouteWillChange } from 'freshservice/tests/lib/stub-router';

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
};

const STUB_USER = {
	privileges: ['manage_agents'],
	userData: {
		privileged_workspaces: {
			manage_agents: [1]
		},
	},
};

module('Integration | Component | admin/status-page/customization/email', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentAccount(STUB_ACCOUNT);
		stubCurrentUser(STUB_USER);
		const router = this.owner.lookup('service:router');

		this.server.createList('email-config', 5);
		this.server.useEmailConfigsFromFactory = true;
		const statusPageMR = this.server.create('status-page', 'withSettings');
		const statusPage = await this.store.find('status-page', statusPageMR.id);
		const sinon = getSinonContext();
		sinon.stub(router, 'transitionTo').callsFake(() => {});
		setProperties(this, {
			statusPage,
			sinon,
			router
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});

	const setVerifiedEmailSettings = (statusPage) => {
		const verified_email = faker.internet.email();
		statusPage.set('settings.reply_email', {
			verified_email,
			draft_email: verified_email,
			verified_type: 'custom'
		});
	}

	const setVerificationPendingEmailSettings = (statusPage) => {
		const draft_email = faker.internet.email();
		const verified_email = `t${draft_email}`;
		statusPage.set('settings.reply_email', {
			draft_email,
			verified_email,
			verified_type: 'custom'
		});
	}

	const setDefaultVerifiedEmailSettings = (statusPage) => {
		const sendFromEmail = statusPage.get('emailConfig.replyEmail');
		statusPage.set('settings.reply_email', {
			draft_email: sendFromEmail,
			verified_email: sendFromEmail,
			verified_type: 'default'
		});
	}

	const renderComponent = async () => {
		await render(hbs`
    <Admin::StatusPage::Customization
				@model={{this.statusPage}}
		/>
    <Admin::StatusPage::Customization::Email
				@model={{this.statusPage}}
			/>
    <div id="status-page-customization-footer"></div>
    `);
	}

  test('it renders', async function(assert) {
		const emailSettingsLink = `/ws/${STUB_ACCOUNT.currentWorkspaceId}/admin/email_configs`;
		setDefaultVerifiedEmailSettings(this.statusPage);
		await renderComponent();
		assert.equal(EMAIL.content.title.text, t('fs.status_page.customization.email.title'), 'Title is rendered');
		assert.equal(EMAIL.content.subTitle.text, t('fs.status_page.customization.email.sub_title'), 'Sub title is rendered');
		assert.equal(EMAIL.content.form.sendFromEmail.label.text, t('fs.status_page.customization.email.send_email.label'), 'Send from email label is rendered');
		assert.equal(EMAIL.content.form.sendFromEmail.hint.linkUrl, emailSettingsLink, 'Hint link is rendered');

		assert.equal(EMAIL.content.form.replyToEmail.draftInputField.label.text, t('fs.status_page.customization.email.reply_to_email.label'), 'Reply to email label is rendered');
		assert.equal(EMAIL.content.form.replyToEmail.sameAsSendFromEmailCheckbox.label.text, t('fs.status_page.customization.email.reply_to_email.same_as_send_email'), 'Same as send from email label is rendered');

		assert.ok(EMAIL.content.form.showUnsubscribeLink.input.checked, 'shows email unsubscribe link by default');
		assert.equal(EMAIL.content.form.showUnsubscribeLink.title.text, t('fs.status_page.customization.email.add_unsubscribe_link.title'), 'renders email unsubscribe switch label');
		assert.equal(EMAIL.content.form.showUnsubscribeLink.description.text, t('fs.status_page.customization.email.add_unsubscribe_link.description'), 'renders email unsubscribe switch description');
	});

	test('it should show send from email dropdown options', async function(assert) {
		const emailConfigs = this.server.schema.emailConfigs.all().models;
		await renderComponent();
		const emailOptions = EMAIL.content.form.sendFromEmail.emailOptions;
		await EMAIL.content.form.sendFromEmail.dropdown.click();

		assert.expect(emailOptions.length + 1);
		assert.equal(emailOptions.length, 5, 'Email options are rendered');
		emailOptions.forEach((option, index) => {
			assert.equal(option.text, emailConfigs[index].replyEmail, 'Email option text is rendered');
		});

	});

	test('it should show verified status for verified email', async function(assert) {
		setVerifiedEmailSettings(this.statusPage);
		await renderComponent();
		assert.equal(EMAIL.content.form.replyToEmail.replyEmailStatus.text, t('fs.common.verified'), 'Reply email status is updated');
		assert.notOk(EMAIL.content.form.replyToEmail.verificationInfo.isPresent, 'Verification info is not shown when email is verified');
	});

	test('it should verify reply and resend verification email', async function(assert) {
		let successFlashSpy = spyFlashMessage('success');
		const DRAFT_EMAIL = 'test@test.com';
		setDefaultVerifiedEmailSettings(this.statusPage);
		await renderComponent();
		this.server.put('/api/_/status/pages/:id/reply-email/verify', () => {
			return new Response(200, {}, {
				reply_email: {
					verified_email: this.statusPage.get('settings.reply_email.verified_email'),
					draft_email: DRAFT_EMAIL,
					verified_type: 'custom'
				}
			});
		});
		this.server.put('/api/_/status/pages/:id/reply-email/resend-verification', () => {
			return new Response(200, {}, {});
		});
		await EMAIL.content.form.replyToEmail.draftInputField.input.fillIn(DRAFT_EMAIL);
		await EMAIL.content.form.replyToEmail.verifyEmailBtn.click();

		assert.ok(successFlashSpy.calledWith(t('fs.status_page.customization.email.reply_to_email.verification_link_shared')), 'Success flash message is shown');
		assert.equal(EMAIL.content.form.replyToEmail.replyEmailStatus.text, t('fs.common.verification_pending'), 'Reply email status is updated');
		assert.equal(EMAIL.content.form.replyToEmail.verificationInfo.text, `${t('fs.status_page.customization.email.reply_to_email.verification_pending', {
			email: this.statusPage.get('settings.reply_email.verified_email')
		})} ${t('fs.status_page.customization.email.reply_to_email.resend_verification')}`, 'Resend verification info is shown');

		await EMAIL.content.form.replyToEmail.verificationInfo.resendVerificationLink.click();
		assert.ok(successFlashSpy.calledWith(t('fs.status_page.customization.email.reply_to_email.verification_link_shared')), 'Resend verification link is sent');
	});

	test('it should refresh reply email verification status', async function(assert) {
		setVerificationPendingEmailSettings(this.statusPage);
		const warningFlashSpy = spyFlashMessage('warning');
		await renderComponent();
		this.server.get('/api/_/status/pages/:id/reply-email/status', () => {
			return new Response(200, {}, {
				reply_email: {
					verified_email: this.statusPage.get('settings.reply_email.verified_email'),
					draft_email: this.statusPage.get('settings.reply_email.draft_email'),
					verified_type: 'custom'
				}
			});
		});
		await EMAIL.content.form.replyToEmail.replyEmailActions.refreshBtn.click();
		assert.ok(warningFlashSpy.calledWith(htmlSafe(t('fs.status_page.customization.email.reply_to_email.verification_in_progress', {
			email: this.statusPage.get('settings.reply_email.verified_email')
		}))), 'Verification still pending message is shown');

		this.server.get('/api/_/status/pages/:id/reply-email/status', () => {
			return new Response(200, {}, {
				reply_email: {
					verified_email: this.statusPage.get('settings.reply_email.draft_email'),
					verified_type: 'custom'
				}
			});
		});
		await EMAIL.content.form.replyToEmail.replyEmailActions.refreshBtn.click();
		assert.equal(EMAIL.content.form.replyToEmail.replyEmailStatus.text, t('fs.common.verified'), 'Reply email status is updated');
	});

	test('it should select same as send from email', async function(assert) {
		await renderComponent();
		await EMAIL.content.form.replyToEmail.sameAsSendFromEmailCheckbox.input.click();
		assert.equal(EMAIL.content.form.replyToEmail.draftInputField.input.value, this.statusPage.get('emailConfig.replyEmail'), 'Reply email is same as send from email');
	});

	test('it should handle validation error on draft email input', async function(assert) {
		setVerificationPendingEmailSettings(this.statusPage);
		await renderComponent();

		assert.ok(EMAIL.content.form.replyToEmail.replyEmailActions.deleteBtn.isPresent, 'Delete button is shown');
		await EMAIL.content.form.replyToEmail.replyEmailActions.deleteBtn.click();
		await EMAIL.footer.submit.click();
		assert.equal(EMAIL.content.form.replyToEmail.draftInputField.error.text, "This field can't be blank", 'Reply email input error cannot be blank');

		await EMAIL.content.form.replyToEmail.draftInputField.input.fillIn('test');
		await EMAIL.footer.submit.click();
		assert.equal(EMAIL.content.form.replyToEmail.draftInputField.error.text, t('fs.validation.invalid_email'), 'Invalid email error is shown');
	});

	test('it should show unverified error message', async function(assert) {
		const dangerFlashSpy = spyFlashMessage('danger');
		setVerificationPendingEmailSettings(this.statusPage);
		await renderComponent();
		this.server.put('/api/_/status/pages/:id', () => {
			return new Response(500, {}, {
				description: 'Email is not verified',
				errors: [{
					detail: {
						message: 'Email is not verified',
						code: 'not_found',
						field: 'reply_email.draft_email'
					}
				}]
			});
		});
		await EMAIL.content.form.replyToEmail.replyEmailActions.deleteBtn.click();
		await EMAIL.content.form.replyToEmail.draftInputField.input.fillIn('test@testdomain.com');
		await EMAIL.footer.submit.click();
		assert.ok(dangerFlashSpy.calledWith(null, { messages: [
			{ text: t('fs.status_page.customization.email.reply_to_email.email_unverified') }
		] }), 'Unverified email error is shown');
	});

	test('it should handle BE errors on email verification', async function(assert) {
		const dangerFlashSpy = spyFlashMessage('danger');
		setVerificationPendingEmailSettings(this.statusPage);
		await renderComponent();
		this.server.put('/api/_/status/pages/:id/reply-email/verify', () => {
			return new Response(500, {},  {
				description: 'Verification link already sent',
				errors: [{
					detail: {
						message: 'Verification link already sent',
						code: 'reply_email_verification_link_already_sent'
					}
				}]
			});
		});
		await EMAIL.content.form.replyToEmail.replyEmailActions.deleteBtn.click();
		await EMAIL.content.form.replyToEmail.draftInputField.input.fillIn('test@test.com');
		await EMAIL.content.form.replyToEmail.verifyEmailBtn.click();
		assert.ok(dangerFlashSpy.calledOnce, 'Error flash message is shown');
	});

	test('it should update status page on form submit', async function(assert) {
		const successFlashSpy = spyFlashMessage('success');
		setDefaultVerifiedEmailSettings(this.statusPage);
		await renderComponent();
		await EMAIL.content.form.sendFromEmail.dropdown.click();
		const emailOptions = EMAIL.content.form.sendFromEmail.emailOptions;
		await emailOptions[1].click();
		await EMAIL.content.form.showUnsubscribeLink.input.click();

		await EMAIL.footer.submit.click();
		assert.ok(successFlashSpy.calledWith(t('fs.status_page.update_success', {
			email: this.statusPage.get('settings.reply_email.draft_email')
		})), 'Success flash message is shown');
	});

	test('it should handle BE errors on status page update', async function(assert) {
		const dangerFlashSpy = spyFlashMessage('danger');
		this.server.updateError = true;
		await renderComponent();
		await EMAIL.content.form.showUnsubscribeLink.input.click();
		await EMAIL.footer.submit.click();
		assert.ok(dangerFlashSpy.calledOnce, 'Error flash message is shown');
	});

	test('it should show discard confirmation modal on form cancel', async function(assert) {
		await renderComponent();
		await EMAIL.content.form.sendFromEmail.dropdown.click();
		const emailOptions = EMAIL.content.form.sendFromEmail.emailOptions;
		await emailOptions[1].click();
		setupRouteWillChange(this.router, 'admin.status-pages.show.customization.email');
		await EMAIL.footer.cancel.click();
		assert.equal(EMAIL.discardPopup.title.text, t('fs.status_page.discard_changes'), 'Discard confirmation modal is shown');
		await EMAIL.discardPopup.footer.submit.click();
    assert.ok(this.router.transitionTo.calledWithMatch('admin.status-pages.show.manage-config'), "Navigated to status page index by rollbacking the changes");
	});

	test('it should close discard confirmation modal on cancel', async function(assert) {
		await renderComponent();
		await EMAIL.content.form.showUnsubscribeLink.input.click();
		setupRouteWillChange(this.router, 'admin.status-pages.show.customization.email');
		await EMAIL.footer.cancel.click();
		this.router.transitionTo.resetHistory();
		await EMAIL.discardPopup.footer.cancel.click();
		assert.ok(this.router.transitionTo.notCalled, "Stayed in email form after clicking cancel");
	});
});
