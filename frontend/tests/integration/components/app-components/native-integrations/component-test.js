import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { A } from '@ember/array';

import { stubNativeService } from 'freshservice/tests/lib/stub-native-service';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const PRIVILEGES = {
	scoped_privileges: { 0: ['reply_ticket'], 1: [], 2: [], 3: [] },
	privileges: ['reply_ticket'],
};

module('Integration | Component | app-components | native-integrations', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.server.loadFixtures('tickets');

		const mockTicket = A(this.server.db.tickets).findBy('display_id', 375);
		const mockTicketData = {
			...mockTicket,
			requesterId: mockTicket.requester_id,
			humanDisplayId: mockTicket.human_display_id,
			displayId: mockTicket.display_id,
			isServiceRequest: false,
		};

		stubCurrentUser(PRIVILEGES);
		stubCurrentAccount();

		this.set('model', mockTicketData);
		this.set('module', 'ticket');
		this.set('mockFunction', () => {});
		this.set('isReadOnly', false);
	});

	test('should not render native integration widgets when no apps are installed', async function (assert) {
		stubNativeService([]);

		await render(hbs`
			<AppComponents::NativeIntegrations
				@model={{this.model}}
				@module={{this.module}}
				@showConversationEditor={{this.mockFunction}}
				@isReadOnly={{this.isReadOnly}}
			/>
		`);

		assert.dom('[data-test-id=jira-collapsible]').doesNotExist();
		assert.dom('[data-test-id=pt-collapsible]').doesNotExist();
		assert.dom('[data-test-id=pagerduty]').doesNotExist();
		assert.dom('[data-test-id=logMeIn-collapsible]').doesNotExist();
		assert.dom('[data-test-id=integrated-app-freshdesk]').doesNotExist();
	});

	test('should render Jira integration when Jira app is installed', async function (assert) {
		stubNativeService(['jira']);

		await render(hbs`
			<AppComponents::NativeIntegrations
				@model={{this.model}}
				@module={{this.module}}
				@showConversationEditor={{this.mockFunction}}
				@isReadOnly={{this.isReadOnly}}
			/>
		`);

		assert.dom('[data-test-id=jira-collapsible]').exists();
	});

	test('should render Pivotal Tracker integration when Pivotal app is installed', async function (assert) {
		stubNativeService(['pivotal_tracker']);

		await render(hbs`
			<AppComponents::NativeIntegrations
				@model={{this.model}}
				@module={{this.module}}
				@showConversationEditor={{this.mockFunction}}
				@isReadOnly={{this.isReadOnly}}
			/>
		`);

		assert.dom('[data-test-id=pt-collapsible]').exists();
	});

	test('should not render Pivotal Tracker when model is a service request', async function (assert) {
		stubNativeService(['pivotal_tracker']);

		this.set('model', {
			...this.model,
			isServiceRequest: true,
		});

		await render(hbs`
			<AppComponents::NativeIntegrations
				@model={{this.model}}
				@module={{this.module}}
				@showConversationEditor={{this.mockFunction}}
				@isReadOnly={{this.isReadOnly}}
			/>
		`);

		assert.dom('[data-test-id=pt-collapsible]').doesNotExist();
	});

	test('should not render LogMeIn when model is a service request', async function (assert) {
		stubNativeService(['logmein']);

		this.set('model', {
			...this.model,
			isServiceRequest: true,
		});

		await render(hbs`
			<AppComponents::NativeIntegrations
				@model={{this.model}}
				@module={{this.module}}
				@showConversationEditor={{this.mockFunction}}
				@isReadOnly={{this.isReadOnly}}
			/>
		`);

		assert.dom('[data-test-id=logMeIn-collapsible]').doesNotExist();
	});

	test('should render Freshdesk integration when Freshdesk app is installed', async function (assert) {
		stubNativeService(['freshdesk']);

		await render(hbs`
			<AppComponents::NativeIntegrations
				@model={{this.model}}
				@module={{this.module}}
				@showConversationEditor={{this.mockFunction}}
				@isReadOnly={{this.isReadOnly}}
			/>
		`);

		assert.dom('[data-test-id=integrated-app-freshdesk]').exists();
	});

	test('should render PagerDuty integration when PagerDuty app is installed', async function (assert) {
		stubNativeService(['pagerduty']);

		await render(hbs`
			<AppComponents::NativeIntegrations
				@model={{this.model}}
				@module={{this.module}}
				@showConversationEditor={{this.mockFunction}}
				@isReadOnly={{this.isReadOnly}}
			/>
		`);

		assert.dom('[data-test-id=pagerduty]').exists();
	});

	test('should render LogMeIn integration when LogMeIn app is installed', async function (assert) {
		stubNativeService(['logmein']);

		await render(hbs`
			<AppComponents::NativeIntegrations
				@model={{this.model}}
				@module={{this.module}}
				@showConversationEditor={{this.mockFunction}}
				@isReadOnly={{this.isReadOnly}}
			/>
		`);

		assert.dom('[data-test-id=logMeIn-collapsible]').exists();
	});
});
