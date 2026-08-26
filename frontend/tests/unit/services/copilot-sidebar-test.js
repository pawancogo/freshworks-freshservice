import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import window from 'ember-window-mock';

import { COPILOT_SIDEBAR_OPEN_LS } from 'freshservice/services/copilot-sidebar';

/** Same key `details-pane-manager` / ticket details use for `copilotSidebar.moduleName`. */
const MODULE_KEY = 'ticket';

module('Unit | Service | copilot-sidebar', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	let copilotSidebar;

	hooks.beforeEach(function () {
		copilotSidebar = this.owner.lookup('service:copilot-sidebar');
		copilotSidebar.moduleName = MODULE_KEY;
		copilotSidebar.model = null;
		window.localStorage.removeItem(COPILOT_SIDEBAR_OPEN_LS);
	});

	test('it registers', function (assert) {
		assert.ok(copilotSidebar);
	});

	test('isCopilotSidebarEnabled is false when model is unset', function (assert) {
		copilotSidebar.model = null;
		assert.false(copilotSidebar.isCopilotSidebarEnabled);
	});

	test('isCopilotSidebarEnabled delegates to current-user when model is set', function (assert) {
		const currentUser = this.owner.lookup('service:current-user');
		const stub = getSinonContext().stub(currentUser, 'isCopilotSidebarEnabled');
		const ticket = { id: 42, workspaceId: 1 };

		copilotSidebar.model = ticket;
		stub.returns(true);
		assert.true(copilotSidebar.isCopilotSidebarEnabled);
		assert.ok(stub.calledOnce);
		assert.strictEqual(stub.firstCall.args[0], ticket);

		stub.resetHistory();
		stub.returns(false);
		assert.false(copilotSidebar.isCopilotSidebarEnabled);
		assert.ok(stub.calledOnce);
		assert.strictEqual(stub.firstCall.args[0], ticket);
	});

	test('getOpenStateFromLS returns true when nothing stored', function (assert) {
		assert.true(copilotSidebar.getOpenStateFromLS());
	});

	test('getOpenStateFromLS reads persisted module value', function (assert) {
		window.localStorage.setItem(
			COPILOT_SIDEBAR_OPEN_LS,
			JSON.stringify({ [MODULE_KEY]: 'false' })
		);
		assert.false(copilotSidebar.getOpenStateFromLS());

		window.localStorage.setItem(
			COPILOT_SIDEBAR_OPEN_LS,
			JSON.stringify({ [MODULE_KEY]: 'true' })
		);
		assert.true(copilotSidebar.getOpenStateFromLS());
	});

	test('toggleSidebar updates isOpen and persists to localStorage', function (assert) {
		copilotSidebar.toggleSidebar(true);
		assert.true(copilotSidebar.isOpen);
		let stored = JSON.parse(window.localStorage.getItem(COPILOT_SIDEBAR_OPEN_LS));
		assert.strictEqual(stored[MODULE_KEY], 'true');

		copilotSidebar.toggleSidebar(false);
		assert.false(copilotSidebar.isOpen);
		stored = JSON.parse(window.localStorage.getItem(COPILOT_SIDEBAR_OPEN_LS));
		assert.strictEqual(stored[MODULE_KEY], 'false');
	});

	test('toggleSidebar toggles copilot-sidebar-visible on #wrap when present and copilot enabled', function (assert) {
		assert.expect(2);
		const wrap = document.createElement('div');
		wrap.id = 'wrap';
		wrap.setAttribute('role', 'main');
		document.body.appendChild(wrap);
		copilotSidebar.appDocumentWrapper = wrap;
		copilotSidebar.model = { id: 1 };
		getSinonContext().stub(this.owner.lookup('service:current-user'), 'isCopilotSidebarEnabled').returns(true);
		const toggleSpy = getSinonContext().spy(wrap.classList, 'toggle');

		try {
			copilotSidebar.toggleSidebar(true);
			assert.ok(toggleSpy.calledWith('copilot-sidebar-visible', true));
			copilotSidebar.toggleSidebar(false);
			assert.ok(toggleSpy.calledWith('copilot-sidebar-visible', false));
		} finally {
			toggleSpy.restore();
			document.body.removeChild(wrap);
		}
	});

	test('toggleSidebar does not toggle layout class when copilot sidebar is disabled', function (assert) {
		assert.expect(1);
		const wrap = document.createElement('div');
		wrap.id = 'wrap';
		wrap.setAttribute('role', 'main');
		document.body.appendChild(wrap);
		copilotSidebar.appDocumentWrapper = wrap;
		copilotSidebar.model = null;
		const toggleSpy = getSinonContext().spy(wrap.classList, 'toggle');

		try {
			copilotSidebar.toggleSidebar(true);
			assert.ok(toggleSpy.notCalled, 'classList is not touched when copilot UI is disabled');
		} finally {
			toggleSpy.restore();
			document.body.removeChild(wrap);
		}
	});

	test('toggleSidebar does not throw when #wrap is absent', function (assert) {
		copilotSidebar.toggleSidebar(true);
		assert.true(copilotSidebar.isOpen);
	});
});
