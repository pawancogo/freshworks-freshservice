import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import approvalChains from 'freshservice/mirage/fixtures/approval_chains';

const chain = approvalChains[0];
const group = chain.approval_groups[0];
const model = { id: 1, displayId: '1', archived: false };

module('Integration | Component | ui-components/common-module/tabs/approvals/approval-chain-list/approval-group', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser({ privileges: [], scoped_privileges: { 0: [] } });
		stubCurrentAccount({ publicUrlRestricted: false });
	});

	async function renderApprovalGroup(_this, hideCreatedBy = false) {
		_this.chain = chain;
		_this.group = group;
		_this.model = model;
		_this.hideCreatedBy = hideCreatedBy;
		_this.editApprovalGroup = () => {};
		_this.updateApprovalGroupList = () => {};
		_this.editEntityAllowed = () => true;
		_this.hasCancelApprovalPermission = () => false;
		_this.hasEditApprovalGroupPermission = false;
		_this.isPublicUrlRestricted = false;
		_this.restrictBusinessAgentAccess = false;
		_this.updateApprovalStatus = () => {};

		await render(hbs`
			<UiComponents::CommonModule::Tabs::Approvals::ApprovalChainList::ApprovalGroup
				@model                      = {{this.model}}
				@modelType                  = "changes"
				@moduleName                 = "change"
				@chain                      = {{this.chain}}
				@group                      = {{this.group}}
				@editApprovalGroup          = {{this.editApprovalGroup}}
				@updateApprovalGroupList    = {{this.updateApprovalGroupList}}
				@editEntityAllowed          = {{this.editEntityAllowed}}
				@hasCancelApprovalPermission = {{this.hasCancelApprovalPermission}}
				@hasEditApprovalGroupPermission = {{this.hasEditApprovalGroupPermission}}
				@isPublicUrlRestricted      = {{this.isPublicUrlRestricted}}
				@restrictBusinessAgentAccess = {{this.restrictBusinessAgentAccess}}
				@updateApprovalStatus       = {{this.updateApprovalStatus}}
				@hideCreatedBy              = {{this.hideCreatedBy}}
			/>
		`);
	}

	test('it hides created-by section when hideCreatedBy is true', async function (assert) {
		assert.expect(1);
		await renderApprovalGroup(this, true);

		const createdByEl = document.querySelector('.approvals-group-created-by');
		assert.notOk(!!createdByEl, 'Created-by section is not in the DOM when hideCreatedBy is true');
	});

	test('it shows created-by section when hideCreatedBy is false', async function (assert) {
		assert.expect(1);
		await renderApprovalGroup(this, false);

		const createdByEl = document.querySelector('.approvals-group-created-by');
		assert.ok(!!createdByEl, 'Created-by section is in the DOM when hideCreatedBy is false');
	});

	test('it adds hide-created-by class to header when hideCreatedBy is true', async function (assert) {
		assert.expect(1);
		await renderApprovalGroup(this, true);

		const headerEl = document.querySelector('.approvals-group-header');
		assert.ok(headerEl?.classList.contains('hide-created-by'), 'Header has hide-created-by class when hideCreatedBy is true');
	});

	test('it does not add hide-created-by class to header when hideCreatedBy is false', async function (assert) {
		assert.expect(1);
		await renderApprovalGroup(this, false);

		const headerEl = document.querySelector('.approvals-group-header');
		assert.notOk(headerEl?.classList.contains('hide-created-by'), 'Header does not have hide-created-by class for existing consumers');
	});
});
