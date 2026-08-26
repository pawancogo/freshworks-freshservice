import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, click } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import sinon from 'sinon';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import details from 'freshservice/tests/pages/components/module-clients/details';
import { DEFAULT_CLIENT_ID, MSP_CLIENT_ID } from 'freshservice/constants/clients/common';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

const TEST_USER = {
	privileges: ['manage_workspace'],
};

module(
	'Integration | Component | module-clients | details | quick-action',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			stubCurrentUser(TEST_USER);
			this.store = this.owner.lookup('service:store');
			await this.store.findAll('workspace');
			const wsRecord = this.store.peekRecord('workspace', 8);
			this.setProperties({
				model: wsRecord,
				router: this.owner.lookup('service:router'),
				navigateClient: sinon.spy(),
				adjacentItems: sinon.stub().resolves({}),
			});
			sinon.stub(this.router, 'transitionTo');
		});

		async function renderComponent() {
			return render(hbs`
				<ModuleClients::Details::QuickAction
					@model={{this.model}}
					@toggleEditModal={{(noop)}}
				/>
			`);
		}

		test('it renders', async function (assert) {
			await render(hbs`
                    <ModuleClients::Details::QuickAction
                        @model={{this.model}}
                        @toggleEditModal={{(noop)}}
                    />
            `);

			assert
				.dom('[data-test-id="module-clients-details-quick-actions"]')
				.exists();
		});

		test('it shows the edit clients button', async function (assert) {
			this.set('model', {
				adjacentItems: sinon.stub().resolves({}),
			});

			await render(hbs`
                    <ModuleClients::Details::QuickAction
                        @model={{this.model}}
                        @toggleEditModal={{(noop)}}
                    />
            `);

			// TODO: Fix this test when using the correct edit form component
			assert.dom('[data-test-id="edit-client"]').exists();
		});

		test('it shows delete and deactivate actions', async function (assert) {
			assert.expect(4);

			this.set('model', {
				id: 11,
				state: CLIENT_STATES.active,
				adjacentItems: sinon.stub().resolves({}),
			});

			await render(hbs`
                    <ModuleClients::Details::QuickAction
                        @model={{this.model}}
                        @toggleEditModal={{(noop)}}
                    />
            `);

			assert.dom('[data-test-id="delete-client"]').doesNotExist();
			assert.dom('[data-test-id="deactivate-client"]').doesNotExist();
			await click('.ember-basic-dropdown-trigger .bulk-action-btn');
			assert.dom('[data-test-id="delete-client"]').doesNotExist();
			assert.dom('[data-test-id="deactivate-client"]').exists();
		});

		test('AppComponents::Navigation renders correctly', async function (assert) {
			await render(hbs`
				<ModuleClients::Details::QuickAction
				@model={{this.model}}
				@toggleEditModal={{(noop)}}
				/>
      		`);

			assert.dom('.navigate-items').exists();
			assert.dom('[data-test-id="item-prev-btn"]').exists();
			assert.dom('[data-test-id="item-next-btn"]').exists();
		});

		test('MSP_ENV: AppComponents::Navigation on click works as expected', async function (assert) {
			this.router = this.owner.lookup('service:router');
			this.server.get('/api/_/workspaces/:id/adjacent_workspaces', () => ({ previous_workspace: null, next_workspace: 3 }));
			this.model.set('state', CLIENT_STATES.active);
			await render(hbs`
				<ModuleClients::Details::QuickAction
					@model={{this.model}}
					@toggleEditModal={{(noop)}}
				/>
			`);

			assert.dom('.navigate-items').exists();
			assert.dom('[data-test-id="item-prev-btn"]').exists();
			assert.ok(details.nextClientBtnExists, 'next client button exists');

			await click('.ember-basic-dropdown-trigger .bulk-action-btn');
			await details.clickNextClientBtn();
			console.log(
				'this.router.transitionTo called with',
				this.router.transitionTo.getCall(0)
			)
			assert.ok(
				this.router.transitionTo.calledWith('clients.show', 3, {
					queryParams: {
						current_tab: 'details',
						selected_item: null,
					},
				}),
				'navigateClient action was called with correct argument'
			);
		});

		test('it should not display more options for default client', async function (assert) {
			this.set('model', {
				...this.store.peekRecord('workspace', DEFAULT_CLIENT_ID),
				...{ adjacentItems: sinon.stub().resolves({}) },
			});
			await renderComponent();
			assert.notOk(
				details.moreOptionsTrigger.isPresent,
				'More options is not applicable for Default client'
			);
		});

		test('it should not display more options for MSP client', async function (assert) {
			this.set('model', {
				...this.store.peekRecord('workspace', MSP_CLIENT_ID),
				...{ adjacentItems: sinon.stub().resolves({}) },
			});
			await renderComponent();
			assert.notOk(
				details.moreOptionsTrigger.isPresent,
				'More options is not applicable for MSP client'
			);
		});

		test('it should deactivate the client', async function (assert) {
			assert.expect(3);
			const successFlash = spyFlashMessage('success');
			this.set('model', this.store.peekRecord('workspace', 11));
			this.model.set('state', CLIENT_STATES.active);
			await renderComponent();

			await details.moreOptionsTrigger.click();
			await details.deactivateClientOption.click();
			assert.ok(
				details.deactivationConfirmModal.isPresent,
				'Deactivation confirmation modal is present'
			);
			this.server.put('/api/_/workspaces/:id', () => {}, 500);
			await details.deactivationConfirmModal.submitButton.click();
			assert.ok(successFlash.notCalled, 'Deactivation failed for the client');

			this.model.set('state', CLIENT_STATES.active);
			await renderComponent();

			await details.moreOptionsTrigger.click();
			await details.deactivateClientOption.click();
			this.server.put('/api/_/workspaces/:id', () => {}, 200);
			await details.deactivationConfirmModal.submitButton.click();
			assert.ok(successFlash.calledOnce, 'Client deactivated successfully');
		});

		test('it should reactivate the client', async function (assert) {
			const successFlash = spyFlashMessage('success');
			this.model.set('state', CLIENT_STATES.inactive);
			await renderComponent();

			await details.moreOptionsTrigger.click();
			this.server.put('/api/_/workspaces/:id', () => {}, 200);
			await details.reactivateClientOption.click();
			assert.ok(successFlash.calledOnce, 'Client reactivated successfully');
		});

		test('it should delete the client', async function (assert) {
			const successFlash = spyFlashMessage('success');
			this.model.set('state', CLIENT_STATES.inactive);
			await renderComponent();

			await details.moreOptionsTrigger.click();
			await details.deleteClientOption.click();
			assert.ok(
				details.deleteConfirmModal.isPresent,
				'Delete client confirmation modal is present'
			);

			await details.fillInClientName('HR Admin');
			this.server.put('/api/_/workspaces/:id', () => ({
                "description": "Validation failed",
                "errors": [
                    {
                        "field": "target_workspace_id",
                        "message": "Target Workspace does not exist. Review the condition.",
                        "code": "dedicated_default_portal_cannot_be_deleted"
                    }
                ]
            }), 400);
			await details.deleteConfirmModal.submitButton.click();
			assert.ok(details.dedicatedDefaultPortalErrorPresent, 'Inline error shown when user tries to delete the client with dedicated default portal');
			this.server.put('/api/_/workspaces/:id', () => {}, 200);
            await details.deleteConfirmModal.submitButton.click();
            assert.ok(successFlash.calledOnce, 'Client deleted successfully');
        });
	}
);
