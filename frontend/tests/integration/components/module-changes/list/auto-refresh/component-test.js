import Service from '@ember/service';
import { sendEvent } from "@ember/object/events";
import { A } from '@ember/array';
import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { click } from '@ember/test-helpers';
import sinon from 'sinon';
import { create, collection, text } from 'ember-cli-page-object';
import { setupTranslations } from 'freshservice/tests/lib/intl';

// Mocks
class MockSocketsChangeAutoRefreshRtsService extends Service {
	createdChanges = A([]);
	updatedChanges = A([]);
	initializeRTSConnection = sinon.spy();
	closeRTSConnection = sinon.stub();
	updateFilters = sinon.spy();
	resetEntities = sinon.spy();
}
const MOCK_VIEW_1 = { id: 'new_and_my_open', name: 'New & My Open Changes' /* , ... */ };
const MOCK_VIEW_2 = { id: 'all_changes', name: 'All Changes' /* , ... */ };

const PAGE = create({
	notificationSections: collection('.notification-section', {
		notificationCount: text('.notification-count'),
		notificationLabel: text('.notification-label')
	}),
});

// Utils
const getNotificationText = () => {
	return [...PAGE.notificationSections].reduce((result, section) => {
		result.push(section.notificationCount.trim());
		result.push(section.notificationLabel.trim());
		return result;
	}, []).join(' ').trim();
}

async function renderComponent() {
	await render(hbs`
		<ModuleChanges::List::AutoRefresh
			@onAutoRefreshReload	= {{this.onAutoRefreshReload}}
			@onChangesUpdated		= {{this.onChangeAutoUpdated}}
			@selectedView			= {{this.selectedView}}
		/>
	`);
}

// Test module
module('Integration | Component | module-changes/list/auto-refresh', function(hooks) {
    setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.owner.register('service:sockets.change-list-auto-refresh-rts', MockSocketsChangeAutoRefreshRtsService);
		this.changeListAutoRefreshRtsService = this.owner.lookup('service:sockets.change-list-auto-refresh-rts');
		let stub = sinon.stub();

		this.setProperties({
			onAutoRefreshReload: stub,
			onChangeAutoUpdated: stub,
			selectedView: MOCK_VIEW_1,
		})
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:sockets.change-list-auto-refresh-rts');
	});

	// 1.
	test('No notification bubble without incoming notifications', async function (assert) {
		await renderComponent();
		assert.notOk(this.element.querySelector('.refresh-notification-with-close'), 'Notification bubble is present, with close icon');
	})

	// 2.
	test('Check for notification bubble with new changes notifications only', async function (assert) {
		const expectedValue = `2 ${this.intl.t('fs.changes.auto_refresh.created.plural')}`;

		// Mock new change notification
		this.changeListAutoRefreshRtsService.createdChanges = A(['0001', '0002']); 	// change display ids

		await renderComponent();
		sendEvent(this.changeListAutoRefreshRtsService, 'changes::updated');

		assert.ok(
			this.changeListAutoRefreshRtsService.updateFilters.calledOnceWith(MOCK_VIEW_1),
			`'updateFilters()' was called as expected`
		);
		assert.ok(
			this.changeListAutoRefreshRtsService.initializeRTSConnection.calledOnce,
			`'initializeRTSConnection()' was called as expected`
		);
		assert.equal(
			getNotificationText(), expectedValue,
			`'${expectedValue}' text is present as expected`
		);
	});

	// 3.
	test('Check for notification bubble with change updates notifications only', async function (assert) {
		const expectedValue = `2 ${this.intl.t('fs.changes.auto_refresh.updated.plural')}`;

		// Mock change update notification
		this.changeListAutoRefreshRtsService.updatedChanges = A(['0003', '0004']);  // change display ids

		await renderComponent();
		sendEvent(this.changeListAutoRefreshRtsService, 'changes::updated');

		assert.equal(getNotificationText(), expectedValue,
			`'${expectedValue}' text is present as expected`
		);
	});


	// 4.
	test('Check for notification bubble with both new and update notifications and click close button', async function (assert) {
		const expectedValue = '2 '+ this.intl.t('fs.changes.auto_refresh.created.plural') + ' 2 ' +this.intl.t('fs.changes.auto_refresh.updated.plural');

		// Mock both new & update notifications
		this.changeListAutoRefreshRtsService.createdChanges = A(['0005', '0006']);  // change display ids
		this.changeListAutoRefreshRtsService.updatedChanges = A(['0007', '0008']);  // change display ids

		await renderComponent();

		assert.equal(getNotificationText(), expectedValue,
			`'${expectedValue}' text is present as expected`
		);

		await click(this.element.querySelector('.refresh-notification-close')); // click close button
		assert.notOk(this.element.querySelector('.refresh-notification-with-close'),
			'Notification bubble is dismissed after close icon click'
		);
	});

	// 5.
	test('Check notification reload icon click', async function (assert) {
		// Mock new notifications
		this.changeListAutoRefreshRtsService.createdChanges = A(['0005', '0006']);  // change display ids
		this.set('reloadSpy', sinon.spy());

		await render(hbs`
			<ModuleChanges::List::AutoRefresh
				@onAutoRefreshReload	= {{this.reloadSpy}}
				@onChangesUpdated		= {{this.onChangeAutoUpdated}}
				@selectedView			= {{this.selectedView}}
			/>
		`);

		await click(this.element.querySelector('button.refresh-notification')); 		// click refresh button

		assert.ok(this.reloadSpy.calledOnce, 'Reload callback was called on clicking reload icon');
		assert.ok(this.changeListAutoRefreshRtsService.resetEntities.calledOnce);
	});

	// 6.
	test('Check action triggered to parent rts service on view param change', async function (assert) {
		// Mock new notifications
		this.changeListAutoRefreshRtsService.createdChanges = A(['0005', '0006']);  // change display ids

		await renderComponent();

		this.set('selectedView', MOCK_VIEW_2);
		assert.ok(this.changeListAutoRefreshRtsService.updateFilters.calledWith(MOCK_VIEW_2),
			`'updateFilter()' was called with new view id as expected`
		);
	});
});
