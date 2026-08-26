import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import Approvals  from 'freshservice/tests/pages/components/ui-components/approvals/approvals';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

module('Integration | Component | module-tickets | details | tabs | approvals', function(hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function() {
			stubCurrentUser({
				...PLAY_GOD_USER,
				privileges: PLAY_GOD_USER.privileges.concat('cancel_ticket_approvals', 'edit_ticket_approval_groups', 'edit_ticket_approval_chains'),
				scoped_privileges: {
					...PLAY_GOD_USER.scoped_privileges,
					0: PLAY_GOD_USER.scoped_privileges[0].concat('cancel_ticket_approvals', 'edit_ticket_approval_groups', 'edit_ticket_approval_chains')
				}
			});
			this.store = this.owner.lookup('service:store');
			this.server.loadFixtures('users');
			this.server.loadFixtures('tickets');
			this.server.loadFixtures('approvals');
		});

		test('should render approval tab component', async function(assert) {
			const mockTicket = await this.store.findRecord('ticket', 369);
			this.model = mockTicket;
			this.additionalOps = { closedEntity: false, resolvedEntity: false }

			await render(hbs `	<UiComponents::CommonModule::Tabs::Approvals
									@model={{this.model}}
									@module={{"tickets"}}
									@additionalOps = {{this.additionalOps}}
									@moduleName="ticket"
								/>	`);
			assert.dom('[data-test-id="approval-tab"]').exists({count: 1}, "Rendered approval tab component");
		});

		test('should render approval tab without approvals', async function(assert) {
			const mockTicket = await this.store.findRecord('ticket', 16);
			this.model = mockTicket;
			this.additionalOps = { closedEntity: false, resolvedEntity: false }

			await render(hbs `	<UiComponents::CommonModule::Tabs::Approvals
									@model={{this.model}}
									@module={{"tickets"}}
									@additionalOps = {{this.additionalOps}}
									@moduleName="ticket"
								/>	`);
			assert.dom('[data-test-id="approval-tab"]').exists({count: 1}, "Rendered approval tab component");
			assert.dom('[data-test-id="approval-list"]').exists({count: 0}, "Rendered approval list container");
			assert.dom('[data-test-id="approval-level-container"]').exists({count: 0}, "Rendered zero approval level");
			assert.dom('[data-test-id="approval-item"]').exists({count: 0}, "Rendered zero approvals");
		});

		test('should render approval tab with approvals', async function(assert) {
			const mockTicket = await this.store.findRecord('ticket', 368);
			this.model = mockTicket;
			this.additionalOps = { closedEntity: false, resolvedEntity: false }

			await render(hbs `	<UiComponents::CommonModule::Tabs::Approvals
									@model={{this.model}}
									@module={{"tickets"}}
									@additionalOps = {{this.additionalOps}}
									@moduleName="ticket"
								/>	`);
			assert.dom('[data-test-id="approval-tab"]').exists({count: 1}, "Rendered approval tab component");
			assert.dom('[data-test-id="approval-list"]').exists({count: 1}, "Rendered approval list container");
			assert.dom('[data-test-id="approval-level-container"]').exists({count: 6}, "Rendered approval levels");
			assert.dom('[data-test-id="approval-item"]').exists({count: 14}, "Rendered approvals");
		});

		test('should render approval chain with approval group', async function(assert) {
			const TEST_ACCOUNT = { temp_features: ["parallel_approvals"] };
			stubCurrentAccount(TEST_ACCOUNT);
			this.model = await this.store.findRecord('ticket', 368);
			this.additionalOps = { closedEntity: false, resolvedEntity: false }

			await render(hbs `	<UiComponents::CommonModule::Tabs::Approvals
				@model={{this.model}}
				@module={{"tickets"}}
				@additionalOps = {{this.additionalOps}}
				@moduleName="ticket"
			/>	`);
			assert.equal(Approvals.approvalChainContainer, 5, "Rendered approval chain");
		});

		test('should render approval chain update with approval group', async function(assert) {
			const TEST_ACCOUNT = { temp_features: ["parallel_approvals"] };
			const successToastrSpy = spyFlashMessage('success');
			stubCurrentAccount(TEST_ACCOUNT);
			this.model = await this.store.findRecord('ticket', 368);
			this.additionalOps = { closedEntity: false, resolvedEntity: false }

			await render(hbs `	<UiComponents::CommonModule::Tabs::Approvals
				@model={{this.model}}
				@module={{"tickets"}}
				@additionalOps = {{this.additionalOps}}
				@moduleName="ticket"
			/>	`);
			await FormFields.selectBasicDropdown('approval-chain-rule-options', this.intl.t('fs.common.approval.approval_chain_rules.anyone'));
			await Approvals.approvalChainUpdateConfirm();
			assert.ok(successToastrSpy.calledOnceWithExactly(this.intl.t('fs.common.approval.approval_chain_rule_updated')), 'approval chain updated toaster is shown');
		});

		test('Should display error messages when attempting to update an approval chain that has already been processed (approved/rejected/cancelled)', async function (assert) {
			const errorResponse = { errors: [{ field: 'status', code: 'invalid_value' }] };
			this.server.put('/api/_/tickets/:ticket_id/approval-chains/:id', errorResponse, 400);

			const dangerFlashSpy = spyFlashMessage('danger');
			const TEST_ACCOUNT = { temp_features: ["parallel_approvals"] };
			stubCurrentAccount(TEST_ACCOUNT);
			this.model = await this.store.findRecord('ticket', 368);
			this.additionalOps = { closedEntity: false, resolvedEntity: false };
			await render(hbs `	<UiComponents::CommonModule::Tabs::Approvals
				@model={{this.model}}
				@module={{"tickets"}}
				@additionalOps = {{this.additionalOps}}
				@moduleName="ticket"
			/>	`);

			await FormFields.selectBasicDropdown('approval-chain-rule-options', this.intl.t('fs.common.approval.approval_chain_rules.anyone'));
			await Approvals.approvalChainUpdateConfirm();
			assert.ok(dangerFlashSpy.calledOnceWithExactly(this.intl.t('fs.common.approval.approval_processed')), 'Error message for cancel approval is shown');
		});
	}
);
