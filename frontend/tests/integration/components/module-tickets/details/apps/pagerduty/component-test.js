import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { A } from "@ember/array";

import { stubNativeService } from "freshservice/tests/lib/stub-native-service";
import pagerdutyPage from 'freshservice/tests/pages/components/module-tickets/pagerduty';

module('Integration | Component | app-components | details | pagerduty', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(){
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures("tickets");
		this.server.loadFixtures("users");

		const mockTicket = A(this.server.db.tickets).findBy("display_id", 375);
		const mockTicketData = {
			requesterId: mockTicket.requester_id,
			displayId: 0
		}
		this.set('model', mockTicketData);

	  });

	test('should show pagerduty initially', async function(assert) {
		stubNativeService(['pagerduty']);

		await render(hbs`<AppComponents::NativeIntegrations::PagerDuty
			@modelId={{this.model.displayId}}
			@moduleLocation="ticket_sidebar" />`);

		assert.ok(pagerdutyPage.isPagerdutyVisible)
		pagerdutyPage.pagerdutyAccordianBtn();
		const link = 'https://dev-freshwork.pagerduty.com/incidents/Q2PPQ9NCMYKF3F'
		assert.equal(pagerdutyPage.pagedutyLink, link)
	});

	test('should show empty state for pagerduty on error', async function(assert) {
		stubNativeService(['pagerduty']);
		const model = this.model;
		this.set('model', {
			...model,
			displayId: 1 // pagerduty integrated_resources will be null
		});

		await render(hbs`<AppComponents::NativeIntegrations::PagerDuty
			@modelId={{this.model.displayId}}
			@moduleLocation="ticket_sidebar" />`);
		
		assert.ok(pagerdutyPage.isPdEmptyStateVisible)
	});

	test('should not show pagerduty if app not installed', async function(assert) {
		stubNativeService([]);

		this.set('model', { displayId: 375, isServiceRequest: false });
		this.set('module', 'ticket');
		this.set('mockFunction', () => {});
		this.set('isReadOnly', false);

		await render(hbs`
			<AppComponents::NativeIntegrations
				@model={{this.model}}
				@module={{this.module}}
				@showConversationEditor={{this.mockFunction}}
				@isReadOnly={{this.isReadOnly}}
			/>
		`);

		assert.dom('[data-test-id="pagerduty"]').doesNotExist();
	});
});