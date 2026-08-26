import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, fillIn } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupMirage } from "ember-cli-mirage/test-support";
import { triggerCopySuccess } from 'ember-cli-clipboard/test-support';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupWindowMock } from 'ember-window-mock';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const TEST_USER = {
	signUpUserNotVerified: true
};

const TEST_MSP_ACCOUNT = {
	full_domain: 'msp.freshservice.com',
	msp: true,
	portalId: 101
};

module('Integration | Component | module-onboarding/explore-portal', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(async function () {
		this.sinon = getSinonContext();
		stubRouter();
		this.store = this.owner.lookup('service:store');
		this.set('showExplorePortalModal', true);
		this.set('toggleModal', () => {
			this.set('showExplorePortalModal', !this.showExplorePortalModal);
		});
	});

	test('it renders Setup Portal and popup closing button functionality is working', async function (assert) {
		await render(hbs`<ModuleOnboarding::ExplorePortal @showExplorePortalModal={{this.showExplorePortalModal}} @toggleModal={{this.toggleModal}}/>`);

		assert.dom('.service-portal .portal-title')
			.exists('setup Portal popup is open')
			.hasText(this.intl.t("onboarding_personalisation.service_portal_title"));

		assert.dom('[data-test-id="close-explore-portal"]')
			.exists('portal closing button exists')
			.hasText(this.intl.t("fs.form.button.cancel"));

		await click('[data-test-id="close-explore-portal"]');
		assert.dom('.service-portal .portal-title').doesNotExist('setup Portal popup is closed')
	});

	test('when api returns status : true on click of explore button', async function (assert) {
		const windowStub = this.sinon.stub(window, 'open');
		const errorFlash = spyFlashMessage('danger');
		const response = { status: true }
		this.server.patch('/api/_/getting-started/account/change-helpdesk-url', () => response)

		await render(hbs`<ModuleOnboarding::ExplorePortal @showExplorePortalModal={{this.showExplorePortalModal}} @toggleModal={{this.toggleModal}}/>`);

		assert.dom('.service-portal .portal-title').exists('setup Portal popup is open')
		assert.dom('.btn-explore').exists('setup portal explore button exists')

		await click('.btn-explore');
		assert.notOk(errorFlash.calledOnce , 'No error occured');
		assert.ok(windowStub.calledWithMatch('/support/home', "_self"), 'Support portal is opened');
		windowStub.restore();
	});

	test('when api returns status : false on click of explore button', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		const response = { status: false }
		this.server.patch('/api/_/getting-started/account/change-helpdesk-url', () => response)

		await render(hbs`<ModuleOnboarding::ExplorePortal @showExplorePortalModal={{this.showExplorePortalModal}} @toggleModal={{this.toggleModal}}/>`);

		await click('.btn-explore');
		assert.ok(errorFlash.calledOnce);
	});

	test('when api returns 500 on click of explore button', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		this.server.patch('/api/_/getting-started/account/change-helpdesk-url', {}, 500)

		await render(hbs`<ModuleOnboarding::ExplorePortal @showExplorePortalModal={{this.showExplorePortalModal}} @toggleModal={{this.toggleModal}}/>`);

		await click('.btn-explore');
		assert.ok(errorFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'References error msg shown');
	});

	test('on click of explore button domain is getting changed', async function (assert) {
		assert.expect(4)
		const windowStub = this.sinon.stub(window, 'open');
		const inputValue = 'localhost1'
		const response = { status: true }
		this.server.patch('/api/_/getting-started/account/change-helpdesk-url', (schema, request) => {
			let data = JSON.parse(request.requestBody)
			assert.equal(data.new_url, inputValue , "new domain is same as what we entered in input");
			return response
		})
		await render(hbs`<ModuleOnboarding::ExplorePortal @showExplorePortalModal={{this.showExplorePortalModal}} @toggleModal={{this.toggleModal}}/>`);

		assert.dom('.service-portal .btn-link-copy').hasAttribute('aria-label', this.intl.t('fs.common.copy'), 'Before copy icon is clicked tooltip text is copy');
		triggerCopySuccess('.service-portal .btn-link-copy')
		assert.dom('.service-portal .btn-link-copy').hasAttribute('aria-label', this.intl.t('fs.common.copied'), 'After copy icon is clicked tooltip text is copied');

		await fillIn('.service-portal .helpdesk-url input', inputValue);
		await click('.btn-explore');
		assert.ok(windowStub.calledWithMatch('/support/home', "_self"), 'Support portal is opened');
		windowStub.restore();
	});

	test('on click of resend activation email text is getting changed with confirmation', async function (assert) {
		stubCurrentUser(TEST_USER);

		await render(hbs`
		<div class="profile-email-verification" id="profile-email-verification" data-email-id="sample@freshservice.com" data-activation-url="/activations/1/send_invite">
			<div class="fs-banner warning custom-warning" data-ts="1720178633507">
				<div class="banner-content">
					<a href="#" class="activation-link" role="button"> Resend email </a> to activate your account
				</div>
			</div>
		</div>
		<ModuleOnboarding::ExplorePortal @showExplorePortalModal={{this.showExplorePortalModal}} @toggleModal={{this.toggleModal}}/>`);

		await click('[data-test-id="onboarding-activation-banner"] .resend-email')
		assert.dom('[data-test-id="onboarding-activation-banner"] .banner-content')
			.exists('Banner is Present when user has not verified the email')
			.hasText(this.intl.t("onboarding_personalisation.check_email"), "After clicking on resend email button text is changed to => Check your email to activate your account");
	});
});

module(
	'Integration | Component | module-onboarding/explore-portal | MSP',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);
		setupWindowMock(hooks);

		hooks.beforeEach(async function () {
			this.sinon = getSinonContext();
			stubRouter();
			this.store = this.owner.lookup('service:store');
			this.set('showExplorePortalModal', true);
			this.set('toggleModal', () => {
				this.set('showExplorePortalModal', !this.showExplorePortalModal);
			});
			stubCurrentAccount(TEST_MSP_ACCOUNT);
			stubCurrentUser(TEST_USER);

			const response = {
				status: true,
				url: 'msp.freshservice.com',
			};
			this.server.patch(
				'/api/_/getting-started/account/change-helpdesk-url',
				() => response
			);

			await render(
				hbs`<ModuleOnboarding::ExplorePortal @showExplorePortalModal={{this.showExplorePortalModal}} @toggleModal={{this.toggleModal}}/>`
			);
		});

		test('MSP_ENV: it renders MSP specific content', async function (assert) {
			assert
				.dom('.onboarding-add-portal')
				.exists('Add portal for clients section is rendered');
			assert
				.dom('.onboarding-add-portal .portal-title')
				.hasText(
					this.intl.t('onboarding_personalisation.add_portal_for_client.title'),
					'Correct title is shown'
				);
			assert
				.dom('.onboarding-add-portal .portal-info')
				.hasText(
					this.intl.t('onboarding_personalisation.add_portal_for_client.info'),
					'Correct info is shown'
				);
			assert
				.dom('.onboarding-add-portal-link')
				.exists('Add portal link is rendered');
			assert
				.dom('.onboarding-add-portal-link')
				.hasAttribute('href')
			assert
				.dom('.onboarding-add-portal-link')
				.hasText(this.intl.t('fs.portals.add_portal'), 'Add portal link has correct text');
			
			const linkElement = this.element.querySelector('.onboarding-add-portal-link');
			const href = linkElement.getAttribute('href');
			assert.ok(
				href.endsWith('/a/admin/portals'),
				`Add portal link has correct route ending. Actual: ${href}`
			);
		});

		test('MSP_ENV: explore portal link has correct href for MSP', async function (assert) {
			const linkElement = this.element.querySelector('.explore-portal-link');
			const href = linkElement.getAttribute('href');
			
			assert.ok(
				href,
				'Explore portal link has href attribute for MSP account'
			);
		});

		test('MSP_ENV: customize portal link works for MSP', async function (assert) {
			stubCurrentUser({ signUpUserNotVerified: false });
			await render(
				hbs`<ModuleOnboarding::ExplorePortal @showExplorePortalModal={{this.showExplorePortalModal}} @toggleModal={{this.toggleModal}}/>`
			);			

			assert
				.dom('.customize-portal-link')
				.exists('Customize portal link exists');
			
			// Check that the link has the correct href attribute
			const linkElement = this.element.querySelector('.customize-portal-link');
			const href = linkElement.getAttribute('href');
			assert.notEqual(href, '#', 'Customize portal link should not be just a hash');
			assert.ok(
				href.length > 1,
				`Customize portal link should have a meaningful href. Actual href: ${href}`
			);
		});

		test('MSP_ENV: edit portal and customize portal links are present and form correct URLs for MSP', async function (assert) {
			stubCurrentUser({ signUpUserNotVerified: false });
			await render(
				hbs`<ModuleOnboarding::ExplorePortal @showExplorePortalModal={{this.showExplorePortalModal}} @toggleModal={{this.toggleModal}}/>`
			);

			assert
				.dom('.customize-portal-link')
				.exists('Customize portal link exists');
			assert
				.dom('[data-test-id="edit-portal"]')
				.exists('Edit portal link exists');

			const editLinkElement = this.element.querySelector('[data-test-id="edit-portal"]');
			const editHref = editLinkElement.getAttribute('href');
			assert.equal(
				editHref,
				'/itil/portals/101/edit',
				'Edit portal link should have the correct URL format'
			);

			const customizeLinkElement = this.element.querySelector('.customize-portal-link');
			const customizeHref = customizeLinkElement.getAttribute('href');
			assert.ok(
				customizeHref.endsWith('/a/portals/101/customise'),
				`Customize portal link should end with correct path. Actual href: ${customizeHref}`
			);
		});
	}
);
