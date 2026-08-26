import Service from '@ember/service';
import Response from 'ember-cli-mirage/response';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import sinon from 'sinon';

import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

class MockService2 extends Service {
	ticketFormFieldHash = Object.freeze({
		status: {
			choices: [
				{ id: 1, value: 'Open' },
				{ id: 2, value: 'Pending' },
				{ id: 3, value: 'Resolved' }
			]
		}
	});
	changeFormFieldHash = Object.freeze({
		status: {
			choices: [
				{ id: 1, value: 'Open' },
				{ id: 2, value: 'Planning' },
				{ id: 3, value: 'Awaiting Approval' },
				{ id: 4, value: 'Pending Release' },
				{ id: 5, value: 'Pending Review' },
				{ id: 6, value: 'Awaiting Closed' }
			]
		}
	});
}

module('Integration | Component | ui-components/quick-assign/status-dropdown', function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.flashMessages = this.owner.lookup('service:flashMessages');
			this.server.loadFixtures('tickets');
			this.server.loadFixtures('changes');
		});

		test('Should render shimmer when data is loading', async function (assert) {
			await render(
				hbs` <UiComponents::QuickAssign::StatusDropdown
					@options = {{hash isComponentDataLoading=true module='ticket'}}
				/>`
			);
			assert.dom('.shimmer-loader').exists({ count: 1 });
		});

		test('Should render Status Dropdown Component & close dropdown when tabbed out', async function (assert) {
			let tickets = await this.store.findAll('ticket');
			this.set('currentTicket', Object.assign(tickets.firstObject, { isEditable: true }));

			this.owner.unregister('service:moduleFields');
			this.owner.register('service:moduleFields', MockService2);

			await render(
				hbs` <UiComponents::QuickAssign::StatusDropdown
					@row = {{this.currentTicket}}
					@options = {{hash isComponentDataLoading=false canEdit=true module='ticket'}}
				/>`
			);

			assert.dom('.status-list-wrapper').exists({ count: 1 });
			await click('.status-list-trigger');
			assert.dom('.status-option').exists({ count: 3 });
		});

		/**
		 *  Change status-dropdown related test cases
		 */
		test('Should render Status Dropdown Component with dynamic change statuses', async function (assert) {
			let changes = await this.store.findAll('change');
			this.set('currentChange', Object.assign(changes.firstObject, { isEditable: true }));

			this.owner.unregister('service:moduleFields');
			this.owner.register('service:moduleFields', MockService2);

			await render(
				hbs` <UiComponents::QuickAssign::StatusDropdown
					@row = {{this.currentChange}}
					@options = {{hash isComponentDataLoading=false canEdit=true module='change'}}
				/>`
			);

			assert.dom('.status-list-wrapper').exists({ count: 1 });
			await click('.status-list-trigger');
			assert.dom('.status-option').exists({ count: 2 }, 'Dynamic change statuses fetched successfully');
		});

		test('Should throw error while fetching change statuses in case of error response', async function (assert) {
			let changes = await this.store.findAll('change');
			this.set('currentChange', Object.assign(changes.firstObject, { isEditable: true }));

			this.owner.unregister('service:moduleFields');
			this.owner.register('service:moduleFields', MockService2);

			const dangerFlash = spyFlashMessage('danger');
			this.server.get('/api/_/changes/:id/fetch_change_status_values', null, 500);

			await render(
				hbs` <UiComponents::QuickAssign::StatusDropdown
					@row = {{this.currentChange}}
					@options = {{hash isComponentDataLoading=false canEdit=true module='change'}}
				/>`
			);

			assert.dom('.status-list-wrapper').exists({ count: 1 });
			await click('.status-list-trigger');
			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.changes.errors.fetch_change_statuses_error')),
				'Unable to fetch the change statuses'
			);
		});

		test('Should throw error while updating change status after dynamic change statuses fetch', async function (assert) {
			let changes = await this.store.findAll('change');
			this.set('currentChange', Object.assign(changes.firstObject, { isEditable: true }));

			this.owner.unregister('service:moduleFields');
			this.owner.register('service:moduleFields', MockService2);

			const dangerSpy = sinon.spy((message, config) => {
				assert.equal(config.messages.length, 3);
				assert.equal(config.messages[0].text, this.intl.t('fs.changes.errors.change_status_error_title'));
				assert.equal(config.messages[2].link.text, this.intl.t('fs.changes.open_change_request'));
				assert.true(config.sticky);
			});
			this.flashMessages.danger = dangerSpy;


			this.server.put('/api/_/changes/quick-action', () => {
				return { errors: [{ detail: { code: 'invalid_value' } }] }
			}, 400);

			await render(
				hbs` <UiComponents::QuickAssign::StatusDropdown
					@row = {{this.currentChange}}
					@options = {{hash isComponentDataLoading=false canEdit=true module='change'}}
				/>`
			);

			assert.dom('.status-list-wrapper').exists({ count: 1 });
			await click('.status-list-trigger');
			assert.dom('.status-option').exists({ count: 2 }, 'Dynamic change statuses fetched successfully');

			await click('.status-dropdown-content .status-list > .status-option:nth-child(2)');

			assert.ok(
				dangerSpy.calledOnce,
				'Unable to update the change status'
			);
		});

		test('Should throw error while updating ticket status to non closure status in case of mandatory fields error response', async function (assert) {
			let tickets = await this.store.findAll('ticket');
			this.set('currentTicket', Object.assign(tickets.firstObject, { isEditable: true }));

			this.owner.unregister('service:moduleFields');
			this.owner.register('service:moduleFields', MockService2);

			const dangerFlash = spyFlashMessage('danger');
			this.router = this.owner.lookup('service:router')
			this.sinon = getSinonContext();
			this.sinon.stub(this.router, 'transitionTo');

			this.server.put('/api/_/tickets/quick_action', () => {
				return { errors: [{  code: 'mandatory_field_missing', description:  {'mandatory_fields': 'Required fields are incomplete'} }] }
			}, 400);

			await render(
				hbs`
				<UiComponents::AppToaster />
				<UiComponents::QuickAssign::StatusDropdown
					@row = {{this.currentTicket}}
					@options = {{hash isComponentDataLoading=false canEdit=true module='ticket'}}
				/>`
			);

			assert.dom('.status-list-wrapper').exists({ count: 1 });
			await click('.status-list-trigger');
			assert.dom('.status-option').exists({ count: 3 }, 'Dynamic ticket statuses fetched successfully');
			await click('.status-dropdown-content .status-list > .status-option:nth-child(1)');
			assert.ok(dangerFlash.calledOnce, 'Unable to update the ticket status due to mandatory fields error');
			await click('.toaster__message .hyperlink-btn');
			assert.ok(this.router.transitionTo.calledOnce);
		});

	}
);
