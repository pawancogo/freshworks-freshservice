import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitUntil } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { set, setProperties } from '@ember/object';
import { create } from 'ember-cli-page-object';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import {
	getStatusIncidentData
} from 'freshservice/tests/integration/helpers/status-page/incident';
import { createUpdates } from 'freshservice/tests/integration/helpers/status-page/update';
import TimelineList from 'freshservice/tests/pages/components/app-components/timeline-list';

const PER_PAGE = 30,
	timelineList = create(TimelineList);

module('Integration | Component | app-components/timeline-list', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		const { statusPage, statusIncident, ticket } = await getStatusIncidentData(this),
			emptyMessage = 'No updates available',
			emptyMsgImgUrl = '/a/assets/images/empty-states/empty-list.svg',
			emptyMsgBtnText = 'add_update',
			sinon = getSinonContext();

		setProperties(this, {
			modelName: 'status-update',
			queryParams: {
				perPage: PER_PAGE,
				page_id: statusPage.id,
				incident_id: statusIncident.id,
				channel_id: ticket.id,
				channel_name: 'tickets',
			},
			onEmptyMsgBtnClick: sinon.spy(),
			emptyMessage,
			emptyMsgImgUrl,
			emptyMsgBtnText,
			showEmptyMsgBtn: true,
			reloadData: true,
			onDataReceived: sinon.spy(),
			statusIncident
		});

	});

	async function renderComponent() {
		await render(hbs`
			<AppComponents::TimelineList
				@modelName={{this.modelName}}
				@queryParams={{this.queryParams}}
				@onEmptyMsgBtnClick={{this.onEmptyMsgBtnClick}}
				@emptyMessage={{this.emptyMessage}}
				@emptyMsgImgUrl={{this.emptyMsgImgUrl}}
				@emptyMsgBtnText={{this.emptyMsgBtnText}}
				@showEmptyMsgBtn={{this.showEmptyMsgBtn}}
				@reloadData={{this.reloadData}}
				@onDataReceived={{this.onDataReceived}} as |item|>
				<div data-test-id="item-content">{{item.id}}</div>
			</AppComponents::TimelineList>`);
	}

	test('it renders', async function (assert) {
		const itemsCount = PER_PAGE - 1;
		createUpdates.call(this, itemsCount, this.statusIncident.id);

		await renderComponent();

		assert.equal(timelineList.items.length, itemsCount, 'Timeline items are rendered');
		assert.ok(timelineList.items.objectAt(0).content.isVisible, 'Yielded content is rendered');

		const onDataReceivedArgs = this.onDataReceived.firstCall.args;
		assert.equal(onDataReceivedArgs[0].length, itemsCount, 'onDataReceived is called with correct data');
	});

	skip('it renders multiple pages items', async function (assert) {
		const itemsCount = 2 * PER_PAGE;
		createUpdates.call(this, itemsCount, this.statusIncident.id);

		await renderComponent();

		// scroll to .infinity-loader to load more items
		document.querySelector('.infinity-loader')?.scrollIntoView();

		await waitUntil(() => {
			return timelineList.items.length === itemsCount;
		});

		assert.equal(timelineList.items.length, itemsCount, 'All pages items are rendered');
	});

	test('it renders empty message when no items are available', async function (assert) {
		await renderComponent();

		assert.equal(timelineList.emptyMsg.message.text, this.emptyMessage, 'Empty message is rendered');
		assert.equal(timelineList.emptyMsg.image.src, this.emptyMsgImgUrl, 'Empty message image is rendered');
		assert.equal(timelineList.emptyMsg.button.text, `t:${this.emptyMsgBtnText}:()`, 'Empty message button is rendered');

		await timelineList.emptyMsg.button.click();

		assert.ok(this.onEmptyMsgBtnClick.calledOnce, 'onEmptyMsgBtnClick action is called');

		// When showEmptyMsgBtn is false
		set(this, 'showEmptyMsgBtn', false);
		await renderComponent();

		assert.notOk(timelineList.emptyMsg.button.isPresent, 'Empty message button is not rendered');
	});
});
