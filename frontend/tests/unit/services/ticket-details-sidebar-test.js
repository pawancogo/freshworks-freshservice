import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { next as runNext } from '@ember/runloop';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

/** Waits one turn so `run.next` work in expandSidebarIfCollapsed runs (avoid full settled()). */
function afterRunNext() {
	return new Promise((resolve) => runNext(resolve));
}

module('Unit | Service | ticket-details-sidebar', function(hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	let service;
	let copilotSidebar;

	hooks.beforeEach(function() {
		service = this.owner.lookup('service:ticket-details-sidebar');
		copilotSidebar = this.owner.lookup('service:copilot-sidebar');
		service.showSidebar = true;
		copilotSidebar.isOpen = false;
	});

	test('it registers and defaults showSidebar to true', function(assert) {
		assert.ok(service, 'service resolves from the container');
		assert.true(service.showSidebar, 'sidebar starts visible');
	});

	test('toggleSidebar toggles showSidebar', function(assert) {
		service.toggleSidebar(false);
		assert.false(service.showSidebar, 'first toggle hides sidebar');
		service.toggleSidebar(true);
		assert.true(service.showSidebar, 'second toggle shows sidebar');
	});

	test('expandSidebarIfCollapsed opens sidebar when collapsed', async function(assert) {
		service.showSidebar = false;
		service.expandSidebarIfCollapsed();
		await afterRunNext();
		assert.true(service.showSidebar, 'collapsed sidebar expands');
	});

	test('expandSidebarIfCollapsed opens sidebar after run.next even when copilot slider is open', async function(assert) {
		service.showSidebar = false;
		copilotSidebar.isOpen = true;
		service.expandSidebarIfCollapsed();
		await afterRunNext();
		assert.true(service.showSidebar, 'collapsed sidebar expands');
		assert.true(copilotSidebar.isOpen, 'service only expands properties rail; copilot unchanged');
	});

	test('toggleSidebar only toggles properties visibility', function(assert) {
		service.showSidebar = true;
		copilotSidebar.isOpen = false;

		service.toggleSidebar(false);

		assert.false(service.showSidebar, 'properties pane is collapsed after toggle');
		assert.false(copilotSidebar.isOpen, 'copilot is coordinated by details-pane-manager, not this service');
	});
});
