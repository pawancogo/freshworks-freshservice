import { module, test } from 'qunit';
import { visit } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import commonUtils from 'freshservice/utils/common';
import sinon from 'sinon';

const TEST_ACCOUNT_WITH_ACTIVITIES_ENABLED = {
	temp_features: ['day_pass_activities'],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 1,
	canSwitchAccountMode: true,
	isSuspended() {
		return false;
	},
	isActive() {
		return true;
	},
	subscription: {
		has_credit_card: true, 
		not_editable_plan: false,
		currency_symbol: '$'
	}
};

const TEST_ACCOUNT_WITHOUT_ACTIVITIES_ENABLED = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 1,
	canSwitchAccountMode: true,
	isSuspended() {
		return false;
	},
	isActive() {
		return true;
	},
	subscription: {
		has_credit_card: true, 
		not_editable_plan: false,
		currency_symbol: '$'
	}
};

const TEST_USER_WITH_MANAGE_ACCOUNT_PRIVILEGE = {
	privileges: ['manage_account']
};

module('Acceptance | admin | day pass page ', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	
	hooks.after(function () {
		this.owner.destroy("service:current-user");
		this.owner.destroy("service:current-account");
		sinon.restore();
	});

	test('Allow to visit Day Pass page', async function (assert) {
		const dayPassUrl = '/admin/day-passes';
		
		stubCurrentAccount(TEST_ACCOUNT_WITH_ACTIVITIES_ENABLED);
		stubCurrentUser(TEST_USER_WITH_MANAGE_ACCOUNT_PRIVILEGE);
		await visit(dayPassUrl);
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes(dayPassUrl), 'Day pass page was visited');
	});

	test('Do not allow to visit Day pass page if account does not have manage_account privilege', async function (assert) {
		const router = this.owner.lookup('service:router');
		const dayPassUrl = '/admin/day-passes';
		stubCurrentAccount();
		stubCurrentUser();
		await visit(dayPassUrl);
		assert.ok(router.currentURL.includes('dashboard'), 'dashboard page was visited');
	});

});
