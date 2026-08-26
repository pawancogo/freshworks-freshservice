import Service from '@ember/service';
import Response from "ember-cli-mirage/response";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

class MockService2 extends Service {
	ticketFormFieldHash = Object.freeze({
		priority: {
			choices: [
				{ id: 1, value: 'Low' },
				{ id: 2, value: 'Medium' },
				{ id: 3, value: 'High' }
			]
		}
	});
}

module('Integration | Component | ui-components/quick-assign/priority-dropdown', function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.server.loadFixtures('tickets');
		});

		test('Should render shimmer when data is loading', async function (assert) {
			await render(
				hbs` <UiComponents::QuickAssign::PriorityDropdown
					@options = {{hash isComponentDataLoading=true module='ticket'}}
				/>`
			);
			assert.dom('.shimmer-loader').exists({ count: 1 });
		});

		test('Should render Priority Dropdown Component', async function (assert) {
			stubCurrentUser({ isRtl: true });

			let failureToasterSpy = spyFlashMessage('danger');

			this.server.put('/api/_/tickets/quick_action', async (schema, request) => {
				let requestBody = JSON.parse(request.requestBody);
				let ticket = schema.tickets.find(requestBody.id);

				if(requestBody.value === 2) {
					ticket.update({ priority: requestBody.value });
					return ticket;
				}

				return new Response(500, {}, {});
			});

			let tickets = await this.store.findAll('ticket');
			this.set('currentTicket', Object.assign(tickets.firstObject, { isEditable: true }));

			this.owner.unregister('service:moduleFields');
			this.owner.register('service:module-fields', MockService2);

			await render(
				hbs` <UiComponents::QuickAssign::PriorityDropdown
					@row = {{this.currentTicket}}
					@options = {{hash isComponentDataLoading=false canEdit=true module='ticket'}}
				/>`
			);

			assert.dom('.priority-list-wrapper').exists({ count: 1 });
			await click('.priority-list-trigger');
			assert.dom('.priority-option').exists({ count: 3 });
			await click('.priority-dropdown-content .priority-list > .priority-option:nth-child(2)');
			await click('.priority-list-trigger');
			await click('.priority-dropdown-content .priority-list > .priority-option:nth-child(3)');
			assert.ok(failureToasterSpy.calledOnce);
		});
	}
);
