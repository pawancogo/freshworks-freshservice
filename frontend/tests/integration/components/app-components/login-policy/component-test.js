import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setProperties } from '@ember/object';
import { t } from 'ember-intl/test-support';
import {
	setupSinonSandbox
} from 'freshservice/tests/lib/sinon-context';
import { create } from 'ember-cli-page-object';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

import loginPolicyObject from 'freshservice/tests/pages/components/app-components/login-policy';
import { AUTH_MODES ,AUTH_MODE_TYPES } from 'freshservice/constants/app-components/login-policy';

const LOGIN_POLICY = create(loginPolicyObject);

const CUSTOM_LOGIN_POLICY = {
	entrypoint_id: "123",
	name: "custom login policy",
	url: "https://login-policy/edit"
};

const DEFAULT_LOGIN_POLICY = {
	entrypoint_id: null,
	name: "default login policy",
	url: "https://login-policy/edit"
};

const STUB_CURRENT_ACCOUNT = {
	temp_features: ['esm_enhancements']
};

//user is not an org admin
const STUB_CURRENT_USER = {
	userId: 'xxxx'
};

module('Integration | Component | app-components/login-policy', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentUser(STUB_CURRENT_USER);
		stubCurrentAccount(STUB_CURRENT_ACCOUNT);
		const authMR = this.server.create('freshid/authentication');
		const orgAdminsMR = this.server.createList('freshid/org-admin', 3);
		setProperties(this, {
			customPolicy: CUSTOM_LOGIN_POLICY,
			defaultPolicy: DEFAULT_LOGIN_POLICY,
			authMR,
			orgAdminsMR
		});
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:store');
	});

  test('it renders custom policy', async function(assert) {
    await render(hbs`<AppComponents::LoginPolicy
			@loginPolicy={{this.customPolicy}}
			@title="title"
		/>`);
		const authModesLength = LOGIN_POLICY.authModes.length;
		assert.expect(5 + authModesLength * 3);
		assert.equal(LOGIN_POLICY.title.text, 'title', 'login policy title is rendered');
		assert.equal(LOGIN_POLICY.policyType.text, t('fs.login_policy.custom_policy'), 'custom policy is rendered');
		assert.notOk(LOGIN_POLICY.editPolicyLink.isVisible, 'edit policy link is not present');
		assert.equal(authModesLength, 4, '4 auth modes are rendered');
		LOGIN_POLICY.authModes.forEach((auth, index) => {
			const authModeType = AUTH_MODE_TYPES[index];
			const authMode = AUTH_MODES[authModeType];
			assert.ok(auth.type.text.includes(authMode.label), 'auth mode is rendered');
			assert.equal(auth.type.icon.name, authMode.icon, 'auth mode icon is rendered');
			// opted will be true/undefined, using !! to get boolean value
			assert.equal(!!auth.icon.opted, this.authMR[authModeType],'auth mode is opted as expected');
		});
		assert.equal(LOGIN_POLICY.authModeInfo.text, t('fs.login_policy.org_subscribers.info'), 'login policy info is rendered');
  });

  test('it renders default policy and org admins list', async function(assert) {
    await render(hbs`<AppComponents::LoginPolicy
			@loginPolicy={{this.defaultPolicy}}
		/>`);
		assert.expect(5 + this.orgAdminsMR.length * 4);
		assert.equal(LOGIN_POLICY.policyType.text, t('fs.login_policy.default_policy'), 'default policy is rendered');
		assert.notOk(LOGIN_POLICY.title.text.length, 'login policy title is not rendered');
		assert.equal(LOGIN_POLICY.orgAdmins.button.text, t('fs.login_policy.show_org_admins_button'), 'show org admin button is rendered');

		await LOGIN_POLICY.orgAdmins.button.click();

		assert.equal(LOGIN_POLICY.orgAdmins.button.text, t('fs.common.hide'), 'hide button is rendered');
		LOGIN_POLICY.orgAdmins.list.forEach((orgAdmin, index) => {
			assert.equal(orgAdmin.name.text, this.orgAdminsMR[index].name, 'org admin name is rendered');
			assert.equal(orgAdmin.email.text, this.orgAdminsMR[index].email, 'org admin name is rendered');
			assert.ok(orgAdmin.copy.isVisible, 'copy button is rendered');
			assert.equal(orgAdmin.copy.clipboardText, this.orgAdminsMR[index].email, 'email is added to the clipboard correctly');
		});

		// check if button is toggling
		await LOGIN_POLICY.orgAdmins.button.click();
		assert.equal(LOGIN_POLICY.orgAdmins.button.text, t('fs.login_policy.show_org_admins_button'), 'show org admin button is rendered and button toggling is working');
  });

  test('when org admin is viewing', async function(assert) {
		stubCurrentUser({
			userId: this.orgAdminsMR[0].id
		})
    await render(hbs`<AppComponents::LoginPolicy
			@loginPolicy={{this.customPolicy}}
			@title="title"
		/>`);
		assert.notOk(LOGIN_POLICY.orgAdmins.isVisible, 'Org admin section is not rendered');
		assert.equal(LOGIN_POLICY.editPolicyLink.text, t('fs.common.edit'), 'edit policy link is present');
		assert.equal(LOGIN_POLICY.editPolicyLink.url, this.customPolicy.url, 'edit policy link url is present');
  });

  test('when server responded with Error', async function(assert) {
		this.server.internalServerError = true;
		const errorToaster = spyFlashMessage('danger');
    await render(hbs`<AppComponents::LoginPolicy
			@loginPolicy={{this.customPolicy}}
			@title="title"
		/>`);
		assert.ok(
			errorToaster.calledOnceWithExactly(t('fs.errors.something_went_wrong')),
			'Error while fetching org admin details'
			);
  });
});
