import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { getFireHydrantApp } from 'freshservice/tests/lib/firehydrant';
import Page from 'freshservice/tests/pages/components/module-tickets/details/firehydrant-widget';

module('Integration | Component | module-tickets/details/firehydrant-widget', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.sinon = getSinonContext();
		this.workspaceId = 8;
		this.fireHydrantApp = getFireHydrantApp();
		this.isLoading = false;
	});

	test('renders marketplace app expanded without registering in widgets-sidebar', async function (assert) {
		const widgetsSidebarService = this.owner.lookup('service:widgets-sidebar');
		const addToWidgetsSpy = this.sinon.spy(widgetsSidebarService, 'addtoWidgets');

		await render(hbs`
			<ModuleTickets::Details::FirehydrantWidget
				@isLoading={{this.isLoading}}
				@fireHydrantApp={{this.fireHydrantApp}}
				@placeholder="ticket_sidebar"
				@page="ticket"
				@workspaceId={{this.workspaceId}}
			/>
		`);

		assert.notOk(addToWidgetsSpy.called);
		assert.true(this.fireHydrantApp.activated);
		assert
			.dom('.firehydrant-widget-section [data-test-id="ui-accordion-trigger"]')
			.hasAttribute('aria-expanded', 'true');
		assert.dom('.firehydrant-widget-section .expandable-app .ember-svg.invert-x').exists();
	});

	test('shows shimmer while loading', async function (assert) {
		this.isLoading = true;
		this.fireHydrantApp = null;

		await render(hbs`
			<ModuleTickets::Details::FirehydrantWidget
				@isLoading={{this.isLoading}}
				@fireHydrantApp={{this.fireHydrantApp}}
				@placeholder="ticket_sidebar"
				@page="ticket"
				@workspaceId={{this.workspaceId}}
			/>
		`);

		assert.ok(Page.shimmer.isVisible);
	});

	test('shows no app or shimmer when not loading and no app', async function (assert) {
		this.fireHydrantApp = null;

		await render(hbs`
			<ModuleTickets::Details::FirehydrantWidget
				@isLoading={{this.isLoading}}
				@fireHydrantApp={{this.fireHydrantApp}}
				@placeholder="ticket_sidebar"
				@page="ticket"
				@workspaceId={{this.workspaceId}}
			/>
		`);

		assert.dom('.firehydrant-widget-section .marketplace-app-container').doesNotExist();
		assert.dom('.firehydrant-widget-section .shimmer-details-sidebar-widget').doesNotExist();
	});
});
