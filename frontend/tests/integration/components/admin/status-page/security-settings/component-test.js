import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, fillIn, triggerKeyEvent } from '@ember/test-helpers';
import { setProperties, set } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { t } from 'ember-intl/test-support';

import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import securitySettings, { statusPageTypeConfirmModals, restrictConfirmModal, cancelConfirmModal } from 'freshservice/tests/pages/components/admin/status-page/security-settings';
import { SIDE_BAR, PAGE_TYPE_OPTIONS, STATUS_PAGE_TYPE_CONFIRMATION_DETAILS, RESTRICT_CONFIRMATION_DETAILS } from 'freshservice/constants/admin/status-page/security-settings';
import { AUTH_MODES ,AUTH_MODE_TYPES, EXTERNAL_AUTH_MODES } from 'freshservice/constants/app-components/login-policy';
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import { setupRouteWillChange } from 'freshservice/tests/lib/stub-router';

const LABEL_ICONS = [
	'globe',
	'lock-private'
];

const STUB_ACCOUNT = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8,
	temp_features:['itom_sp_asm']
};

//user is not an org admin
const STUB_CURRENT_USER = {
	userId: "999999"
};

const PRIVATE_STATUS_PAGE_SETTINGS = {
	settings: {
		login_policy: {
			entrypoint_id: null,
			name: 'default login policy',
			url: 'https://default-policy-ss.com'
		},
		ip_ranges: [],
		reply_email: { "verified_type": "default", "verified_email": "noreply@freshservice.com" }
	},
	private: true
};

const EMAIL_DOMAINS_INPUT = '#inp-field-email-domains-multiselect';
const VALID_DOMAINS = ['acme.com', 'example.com', 'domain3.com'];

module('Integration | Component | admin/status-page/security-settings', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentUser(STUB_CURRENT_USER);
		stubCurrentAccount(STUB_ACCOUNT);
		const sinon = getSinonContext();
		const router = this.owner.lookup('service:router');
		sinon.stub(router, 'transitionTo');
		setupRouteWillChange(router, router.currentRoute?.name);
		setProperties(this, {
			router,
			successFlash : spyFlashMessage('success'),
			dangerFlash : spyFlashMessage('danger'),
			sinon
		});
		await this.store.findAll('workspace');
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});

	const createStatusPage = async function(customValues) {
		if(customValues) {
			this.server.create('status-page', customValues);
		} else {
			this.server.create('status-page', 'withSettings');
		}
		const statusPages = await this.store.findAll('status-page');
		set(this, 'statusPage', statusPages.firstObject);
	}

	const renderComponent = async function(customValues) {
		await createStatusPage.call(this, customValues);
		return render(hbs`<Admin::StatusPage::SecuritySettings
			@model = {{this.statusPage}}
		/>`);
	};

	const addChangeinForm = async function() {
		await securitySettings.form.ipRestrictions.ipRestrictionsSwitch.click();
	}

  test('it renders', async function(assert) {
    await renderComponent.call(this);
		assert.expect(25);
		assert.equal(securitySettings.header.title.text, t('fs.status_page.security_settings.title'), 'security settings title is rendered');
		assert.equal(securitySettings.header.description.text, t('fs.status_page.security_settings.description'), 'security settings description is rendered');

		//status page type
		assert.equal(securitySettings.form.statusPageType.label.text, t('fs.status_page.security_settings.status_page_type.label'), 'security settings status page type label is rendered');
		securitySettings.form.statusPageType.statusPageOptionLabel.labels.forEach((label, index) => {
			assert.equal(label.icon.name, LABEL_ICONS[index], 'label icon is rendered');
			assert.equal(label.title.text, PAGE_TYPE_OPTIONS[index].label, 'label title is rendered');
			assert.equal(label.description.text, PAGE_TYPE_OPTIONS[index].description, 'label description is rendered');
		});

		//sidebar
		securitySettings.sidebar.sections.forEach((section, index) => {
			const expectedSection = SIDE_BAR[index];
			assert.equal(section.header.text, expectedSection.title, 'header is rendered');
			section.contentList.forEach((description, index) => {
				assert.equal(description.text, expectedSection.description[index].text, 'description is rendered');
			});
			assert.equal(section.link.text, expectedSection.link.name, 'link is rendered');
			assert.equal(section.link.url, expectedSection.link.url, 'link url is rendered');
			assert.ok(section.link.icon.isVisible, 'link icon is rendered');
		});
  });

	test('should render status page type section', async function(assert) {

    await renderComponent.call(this);
		const selectedOptionIndex = this.statusPage.private ? 1 : 0;
		const remainingOptionIndex = selectedOptionIndex === 1 ? 0 : 1;
		const selectedOption = securitySettings.form.statusPageType.radioFields[selectedOptionIndex];
		const remainingOption = securitySettings.form.statusPageType.radioFields[remainingOptionIndex];
		let typeConfirmationKey = this.statusPage.private ? 'TO_PUBLIC' : 'TO_PRIVATE';
		let typeConfirmDetails = STATUS_PAGE_TYPE_CONFIRMATION_DETAILS[typeConfirmationKey];
		//assert if option is selected
		assert.ok(selectedOption.input.checked, 'input is selected');
		assert.ok(selectedOption.selectedIcon.isVisible, 'selected icon is visible');
		assert.notOk(remainingOption.input.checked, 'input is selected');
		assert.ok(remainingOption.selectedIcon.isHidden, 'selected icon is hidden');

		//should not make any action when clicked on selected option
		await selectedOption.input.click();
		assert.notOk(statusPageTypeConfirmModals.isVisible, 'Status page type confirm modal is not opened');

		//private <-> public
		await remainingOption.input.click();
		assert.equal(statusPageTypeConfirmModals.header.text, t(typeConfirmDetails.title), 'status page type confirm modal header is rendered');
		assert.equal(statusPageTypeConfirmModals.description.text, t(typeConfirmDetails.description), 'status page type confirm modal description is rendered');
		assert.equal(statusPageTypeConfirmModals.footer.cancel.text, t('fs.common.cancel'), 'status page type confirm modal cancel button is rendered');
		assert.equal(statusPageTypeConfirmModals.footer.submit.text, t('fs.form.button.convert'), 'status page type confirm modal submit button is rendered');

		//cancel action
		await statusPageTypeConfirmModals.footer.cancel.click();
		assert.notOk(statusPageTypeConfirmModals.isVisible, 'Status page type confirm modal is closed');

		//submit action
		await remainingOption.input.click();
		await statusPageTypeConfirmModals.footer.submit.click();

		assert.ok(this.successFlash.calledOnceWithExactly(t('fs.status_page.security_settings.update_success')), 'status page type is updated successfully');
		assert.notOk(statusPageTypeConfirmModals.isVisible, 'Status page type confirm modal is closed successfully');

		//public <-> private
		typeConfirmationKey = this.statusPage.private ? 'TO_PUBLIC' : 'TO_PRIVATE';
		typeConfirmDetails = STATUS_PAGE_TYPE_CONFIRMATION_DETAILS[typeConfirmationKey];
		await selectedOption.input.click();

		assert.equal(statusPageTypeConfirmModals.header.text, t(typeConfirmDetails.title), 'status page type confirm modal header is rendered');
		assert.equal(statusPageTypeConfirmModals.description.text, t(typeConfirmDetails.description), 'status page type confirm modal description is rendered');
		assert.equal(statusPageTypeConfirmModals.footer.cancel.text, t('fs.common.cancel'), 'status page type confirm modal cancel button is rendered');
		assert.equal(statusPageTypeConfirmModals.footer.submit.text, t('fs.form.button.convert'), 'status page type confirm modal submit button is rendered');

		//when BE is responded with error
		this.server.updateError = true;
		await statusPageTypeConfirmModals.footer.submit.click();
		assert.ok(this.dangerFlash.calledOnceWithExactly(t('fs.errors.something_went_wrong')), 'status page type is not updated');
		this.server.updateError = false;
  });

	test('should render login policy section - custom login policy', async function(assert) {
		const authMR = this.server.create('freshid/authentication');
		const orgAdminsMR = this.server.createList('freshid/org-admin', 3);
		const subscriberLoginPolicy = securitySettings.form.loginPolicy.subscriberLoginPolicy;

		// custom policy
		await renderComponent.call(this);
		const authModesLength = subscriberLoginPolicy.authModes.length;

		assert.expect(10 + authModesLength * 3 + orgAdminsMR.length * 4);
		assert.equal(securitySettings.form.loginPolicy.title.text, t('fs.login_policy.header'), 'login policy header is rendered');
		assert.equal(securitySettings.form.loginPolicy.description.text, t('fs.status_page.security_settings.login_policy.public'), 'login policy description is rendered');
		assert.equal(subscriberLoginPolicy.title.text, t('fs.status_page.security_settings.login_policy.title'), 'subscriber login policy title is rendered');
		assert.equal(subscriberLoginPolicy.policyType.text, t('fs.login_policy.custom_policy'), 'custom policy is rendered');
		assert.notOk(subscriberLoginPolicy.editPolicyLink.isVisible, 'edit policy link is not present');
		assert.equal(authModesLength, 4, '4 auth modes are rendered');
		subscriberLoginPolicy.authModes.forEach((auth, index) => {
			const authModeType = AUTH_MODE_TYPES[index];
			const authMode = AUTH_MODES[authModeType];
			assert.ok(auth.type.text.includes(authMode.label), 'auth mode is rendered');
			assert.equal(auth.type.icon.name, authMode.icon, 'auth mode icon is rendered');
			// opted will be true/undefined, using !! to get boolean value
			assert.equal(!!auth.icon.opted, authMR[authModeType],'auth mode is opted as expected');
		});
		assert.equal(subscriberLoginPolicy.authModeInfo.text, t('fs.login_policy.org_subscribers.info'), 'subscriber login policy info is rendered');
		assert.equal(subscriberLoginPolicy.orgAdmins.button.text, t('fs.login_policy.show_org_admins_button'), 'show org admin button is rendered');

		// org admins list
		await subscriberLoginPolicy.orgAdmins.button.click();

		assert.equal(subscriberLoginPolicy.orgAdmins.button.text, t('fs.common.hide'), 'hide button is rendered');
		subscriberLoginPolicy.orgAdmins.list.forEach((orgAdmin, index) => {
			assert.equal(orgAdmin.name.text, orgAdminsMR[index].name, 'org admin name is rendered');
			assert.equal(orgAdmin.email.text, orgAdminsMR[index].email, 'org admin name is rendered');
			assert.ok(orgAdmin.copy.isVisible, 'copy button is rendered');
			assert.equal(orgAdmin.copy.clipboardText, orgAdminsMR[index].email, 'email is added to the clipboard correctly');
		});

		// check if button is toggling
		await subscriberLoginPolicy.orgAdmins.button.click();
		assert.equal(subscriberLoginPolicy.orgAdmins.button.text, t('fs.login_policy.show_org_admins_button'), 'show org admin button is rendered and button toggling is working');
  });

	test('should render login policy section - default login policy and org admin user', async function(assert) {
		this.server.create('freshid/authentication');
		const orgAdminsMR = this.server.createList('freshid/org-admin', 3);
		const subscriberLoginPolicy = securitySettings.form.loginPolicy.subscriberLoginPolicy;
		const externalUserLoginPolicy = securitySettings.form.loginPolicy.externalUserLoginPolicy;
		// current user is an org admin
		stubCurrentUser({
			userId: orgAdminsMR[0].id
		})

		// settings with default login policy
		const settings = {
			login_policy: {
				entrypoint_id: null,
				name: 'default login policy',
				url: 'https://default-policy-ss.com'
			},
			ip_ranges: [],
			reply_email:{"verified_type": "default", "verified_email": "noreply@freshservice.com"}
		};

		await renderComponent.call(this, { settings, private: true});

		const externalUserAuthModesLength = externalUserLoginPolicy.authModes.length;
		const externalUserAuthMode = externalUserLoginPolicy.authModes[0];

		assert.equal(securitySettings.form.loginPolicy.description.text, t('fs.status_page.security_settings.login_policy.private'), 'login policy description for private status page is rendered');
		assert.equal(subscriberLoginPolicy.policyType.text, t('fs.login_policy.default_policy'), 'default policy is rendered');
		assert.notOk(subscriberLoginPolicy.orgAdmins.isVisible, 'Org admin section is not rendered');
		assert.equal(subscriberLoginPolicy.editPolicyLink.text, t('fs.common.edit'), 'edit policy link is present');
		assert.equal(subscriberLoginPolicy.editPolicyLink.url, settings.login_policy.url, 'edit policy link url is present');

		//external user
		assert.equal(externalUserLoginPolicy.title.text, t('fs.status_page.security_settings.login_policy.external_subscribers.title'), 'external user login policy title is rendered');
		assert.equal(externalUserLoginPolicy.info.text, t('fs.status_page.security_settings.login_policy.external_subscribers.info'), 'external user login policy info is rendered');
		assert.equal(externalUserAuthModesLength, EXTERNAL_AUTH_MODES.length, 'all auth modes for external login user are rendered');
		assert.ok(externalUserAuthMode.type.text.includes(EXTERNAL_AUTH_MODES[0].label), 'auth mode is rendered');
		assert.equal(externalUserAuthMode.type.icon.name, EXTERNAL_AUTH_MODES[0].icon, 'auth mode icon is rendered');
		assert.ok(externalUserAuthMode.icon.opted,'auth mode is opted by default');
  });

	test('should render ip restrictions section', async function(assert) {
		await renderComponent.call(this);
		const ipRestrictions = securitySettings.form.ipRestrictions;

		assert.equal(ipRestrictions.title.text, t('fs.status_page.security_settings.ip_restrictions.label'), 'ip restrictions title is rendered');
		assert.equal(ipRestrictions.ipRestrictionsDetails.title.text, t('fs.status_page.security_settings.ip_restrictions.title'), 'ip restrictions details title is rendered');
		assert.equal(ipRestrictions.ipRestrictionsDetails.description.text, t('fs.status_page.security_settings.ip_restrictions.sub_title'), 'ip restrictions details description is rendered');
	});

	test('should render ip restrictions section - ip ranges', async function(assert) {
		await renderComponent.call(this);
		const ipRestrictions = securitySettings.form.ipRestrictions;
		const ipRanges = ipRestrictions.ipRanges;

		assert.equal(ipRanges.header.text, t('fs.ip_ranges.label'), 'renders ip range header successfully');
		assert.ok(ipRanges.ipRangeRows.length, 'renders ip ranges by default if exists');
		assert.equal(ipRanges.ipRangeRows.length, this.statusPage.settings.ip_ranges.length, 'renders all the ip ranges');
		assert.ok(ipRestrictions.ipRestrictionsSwitch.enabled, 'ip restrictions switch is enabled as ip range exist by default');

		assert.equal(ipRanges.addNewIPRangeButton.text, t('fs.form.button.add_new'), 'renders add new button');
		assert.ok(ipRanges.addNewIPRangeButton.addIcon.isVisible, 'renders addIcon successfully');

		//removes all ip ranges if ip restrictions switch is disabled
		await ipRestrictions.ipRestrictionsSwitch.click();
		assert.notOk(ipRestrictions.ipRestrictionsSwitch.enabled, 'ip restrictions switch is disabled');
		assert.equal(ipRanges.ipRangeRows.length, 0, 'removes all the ip ranges');

		//creates an empty ip range if ip restrictions switch is enabled
		await ipRestrictions.ipRestrictionsSwitch.click();
		const firstIPRangeRow = ipRanges.ipRangeRows[0].ipRangeRow;

		assert.ok(ipRestrictions.ipRestrictionsSwitch.enabled, 'ip restrictions switch is toggled');
		assert.equal(ipRanges.ipRangeRows.length, 1, 'adds 1 ip range');
		assert.ok(firstIPRangeRow.delete.isVisible, 'renders delete button');
		assert.ok(firstIPRangeRow.delete.disabled, 'delete button is disabled');

		assert.equal(firstIPRangeRow.startIPInputField.placeholder, t('fs.ip_ranges.start_ip'), 'renders start ip input field with placeholder');
		assert.equal(firstIPRangeRow.startIPInputField.value.length, 0, 'renders empty start ip input field');

		assert.ok(firstIPRangeRow.text.includes(t('fs.ip_ranges.to')), 'renders "to" label successfully');

		assert.equal(firstIPRangeRow.endIPInputField.placeholder, t('fs.ip_ranges.end_ip'), 'renders end ip input field with placeholder');
		assert.equal(firstIPRangeRow.endIPInputField.value.length, 0, 'renders empty end ip input field');
	});

	test('ip restrictions section - should be able to add and delete ip range', async function(assert) {
		await renderComponent.call(this);
		const ipRestrictions = securitySettings.form.ipRestrictions;
		const ipRanges = ipRestrictions.ipRanges;
		let prevIpRangeRowsLength = ipRestrictions.ipRanges.ipRangeRows.length;

		// add ip range
		await ipRanges.addNewIPRangeButton.click();
		assert.equal(ipRanges.ipRangeRows.length,prevIpRangeRowsLength + 1, '1 new ip range row is added');

		// delete ip range
		const ipRangeRows = ipRestrictions.ipRanges.ipRangeRows;
		prevIpRangeRowsLength = ipRangeRows.length;
		const lastIPRangeRow = ipRangeRows[ipRangeRows.length - 1].ipRangeRow;
		await lastIPRangeRow.delete.click();
		assert.equal(ipRangeRows.length, prevIpRangeRowsLength - 1, '1 ipRange row is deleted successfully');
	});

	test('security settings footer', async function(assert) {
		await renderComponent.call(this);
		assert.equal(securitySettings.footer.submit.text, t('fs.common.save'), 'security settings submit button is rendered');
		assert.equal(securitySettings.footer.cancel.text, t('fs.common.cancel'), 'security settings cancel button is rendered');

		// submit is disabled on render
		assert.ok(securitySettings.footer.submit.disabled, 'security settings submit button is disabled by default');

		// submit is enabled if any changes are made in form
		await addChangeinForm();
		assert.notOk(securitySettings.footer.submit.disabled, 'security settings submit button is enabled when form is changed');
	});

	test('security settings footer - cancel action when no changes in the form', async function(assert) {
		await renderComponent.call(this);


		await securitySettings.footer.cancel.click();

		assert.ok(this.router.transitionTo.calledWithMatch(STATUS_PAGES_ROUTES.MANAGE_CONFIG));

	});

	test('security settings footer - cancel action when changes are made in the form', async function(assert) {
		await renderComponent.call(this);
		await addChangeinForm();

		await securitySettings.footer.cancel.click();

		assert.equal(cancelConfirmModal.header.text, t('fs.status_page.discard_changes'), 'cancel confirm modal header is rendered');
		assert.equal(cancelConfirmModal.description.text, t('fs.status_page.security_settings.discard_description'), 'cancel confirm modal description is rendered');
		assert.equal(cancelConfirmModal.footer.cancel.text, t('fs.common.cancel'), 'cancel confirm modal cancel button is rendered');
		assert.equal(cancelConfirmModal.footer.submit.text, t('fs.status_page.discard'), 'cancel confirm modal submit button is rendered');

		// click on cancel - modal should close
		await cancelConfirmModal.footer.cancel.click();
		assert.notOk(cancelConfirmModal.isVisible, 'cancel confirm modal is closed');

		await securitySettings.footer.cancel.click();

		// click on discard - modal should close and also move to index page
		await cancelConfirmModal.footer.submit.click();

		assert.ok(this.router.transitionTo.calledWithMatch(STATUS_PAGES_ROUTES.MANAGE_CONFIG));

	});

	test('security settings footer - submit action', async function(assert) {
		await renderComponent.call(this);
		await addChangeinForm();


		await securitySettings.footer.submit.click();

		assert.ok(this.successFlash.calledOnceWithExactly(t('fs.status_page.security_settings.update_success')), 'status page is updated successfully');
		assert.ok(this.router.transitionTo.calledWithMatch(STATUS_PAGES_ROUTES.MANAGE_CONFIG), 'routed to index page after updating status page');
	});

	test('security settings footer - should not save status page if validation error exist', async function(assert) {
		await renderComponent.call(this);

		const ipRestrictions = securitySettings.form.ipRestrictions;
		const firstRow = ipRestrictions.ipRanges.ipRangeRows[0];
		const startIPInput = firstRow.ipRangeRow.startIPInputField;

		//invalid input
		const invalidIPValue = '126.0.abc.123';
		await startIPInput.fillIn(invalidIPValue);

		await securitySettings.footer.submit.click();

		assert.equal(firstRow.errorMessage.text, t('fs.validation.invalid_ip_address'), 'renders error message');
		assert.notOk(this.successFlash.calledOnceWithExactly(t('fs.status_page.security_settings.update_success')), 'status page is not saved');
	});

	test('when BE responded with error - save status page', async function(assert) {
		await renderComponent.call(this);
		await addChangeinForm();

		this.server.inValidIPRange = true;
		await securitySettings.footer.submit.click();

		assert.ok(this.dangerFlash.calledOnceWithExactly(t('fs.status_page.errors.invalid_ip_range')), 'handles BE error successfully');
	});

	// --- Email domains: form-level (external subscribers, confirmation, save) ---

	test('[test-id: 61809357] should display external subscribers section when restrict toggle is OFF', async function(assert) {
		this.server.create('freshid/authentication');
		await renderComponent.call(this, { ...PRIVATE_STATUS_PAGE_SETTINGS });
		const externalUserLoginPolicy = securitySettings.form.loginPolicy.externalUserLoginPolicy;

		assert.ok(externalUserLoginPolicy.isVisible, 'external subscribers section is visible when toggle is OFF');
		assert.equal(externalUserLoginPolicy.title.text, t('fs.status_page.security_settings.login_policy.external_subscribers.title'), 'external subscribers title is rendered');
	});

	test('[test-id: 61809358] should hide external subscribers section when restrict toggle is ON', async function(assert) {
		this.server.create('freshid/authentication');
		await renderComponent.call(this, {
			...PRIVATE_STATUS_PAGE_SETTINGS,
			settings: { ...PRIVATE_STATUS_PAGE_SETTINGS.settings, restrict_to_internal_users: true }
		});
		const externalUserLoginPolicy = securitySettings.form.loginPolicy.externalUserLoginPolicy;

		assert.notOk(externalUserLoginPolicy.isVisible, 'external subscribers section is hidden when toggle is ON');
	});

	test('[test-id: 61809386, 61809388] external subscribers section reappears after switching restrict toggle from ON to OFF', async function(assert) {
		this.server.create('freshid/authentication');
		await renderComponent.call(this, {
			...PRIVATE_STATUS_PAGE_SETTINGS,
			settings: { ...PRIVATE_STATUS_PAGE_SETTINGS.settings, restrict_to_internal_users: true }
		});
		const externalUserLoginPolicy = securitySettings.form.loginPolicy.externalUserLoginPolicy;
		const emailDomains = securitySettings.form.emailDomains;

		assert.notOk(externalUserLoginPolicy.isVisible, 'external subscribers section is hidden when toggle starts ON');

		await emailDomains.restrictionToggle.toggle.click();

		assert.ok(externalUserLoginPolicy.isVisible, 'external subscribers section reappears after switching toggle from ON to OFF');
	});

	// --- Email domains: Restrict confirmation dialog ---

	test('should show restrict confirmation dialog on save and handle confirm and cancel actions', async function(assert) {
		this.server.create('freshid/authentication');
		await renderComponent.call(this, { ...PRIVATE_STATUS_PAGE_SETTINGS });
		const emailDomains = securitySettings.form.emailDomains;

		await emailDomains.restrictionToggle.toggle.click();
		await fillIn(EMAIL_DOMAINS_INPUT, VALID_DOMAINS[0]);
		await triggerKeyEvent(EMAIL_DOMAINS_INPUT, 'keydown', 'Enter');

		await securitySettings.footer.submit.click();

		assert.ok(restrictConfirmModal.isVisible, 'restrict confirmation modal is shown');
		assert.equal(restrictConfirmModal.header.text, t(RESTRICT_CONFIRMATION_DETAILS.enable.title), 'enable confirmation title is rendered');
		assert.equal(restrictConfirmModal.description.text, t(RESTRICT_CONFIRMATION_DETAILS.enable.description), 'enable confirmation description is rendered');

		await restrictConfirmModal.footer.cancel.click();

		assert.notOk(restrictConfirmModal.isVisible, 'modal is closed after cancel');
		assert.notOk(this.successFlash.called, 'status page is not saved on cancel');

		await securitySettings.footer.submit.click();
		await restrictConfirmModal.footer.submit.click();

		assert.notOk(restrictConfirmModal.isVisible, 'modal is closed after confirm');
		assert.ok(this.successFlash.calledOnceWithExactly(t('fs.status_page.security_settings.update_success')), 'status page is saved on confirm');
	});

	// --- Email domains: Save ---

	test('[test-id: 61809354] should save email domains configuration successfully', async function(assert) {
		await renderComponent.call(this);

		await fillIn(EMAIL_DOMAINS_INPUT, VALID_DOMAINS[0]);
		await triggerKeyEvent(EMAIL_DOMAINS_INPUT, 'keydown', 'Enter');
		await fillIn(EMAIL_DOMAINS_INPUT, VALID_DOMAINS[1]);
		await triggerKeyEvent(EMAIL_DOMAINS_INPUT, 'keydown', 'Enter');

		await securitySettings.footer.submit.click();

		assert.ok(this.successFlash.calledOnceWithExactly(t('fs.status_page.security_settings.update_success')), 'success notification is shown');
		assert.ok(this.router.transitionTo.calledOnceWithExactly(STATUS_PAGES_ROUTES.MANAGE_CONFIG), 'navigated to manage config after save');
	});
});
