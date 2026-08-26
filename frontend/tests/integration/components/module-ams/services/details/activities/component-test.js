import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, find } from '@ember/test-helpers';
import EmberObject from "@ember/object";
import { hbs } from 'ember-cli-htmlbars';
import sinon from "sinon";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import SERVICES from 'freshservice/mirage/fixtures/services';
import ACTIVITIES from 'freshservice/mirage/fixtures/service-activities';

import activities from 'freshservice/tests/pages/components/module-ams/services/activities';

const TEST_ACCOUNT = {
	features: ['service_awareness']
};

const TEST_SERVICE = SERVICES[0];

async function renderComponent() {
	await render(hbs`<ModuleAms::Services::Details::Activities @model={{this.model}}/>`);
}

module('Integration | Component | module-ams | services | details | activities', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount(TEST_ACCOUNT);
		String.prototype.parseQuery = sinon.stub();
		String.prototype.parseQuery.returns(ACTIVITIES[1].meta.start_token);
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
		delete String.prototype.parseQuery;
	});

	// 1. Empty state check
	test('it should display empty state if no activities', async function (assert) {
    let model = EmberObject.extend({
			fetchAllActivities: function() {return { activities:[] }}
		});
		this.set("model", model.create(TEST_SERVICE));

		await renderComponent();

		assert.ok(activities.isEmpty, 'Empty state is displayed successfully');
	});

	// 2. Display records
	test('it should display list of activities', async function (assert) {
    let model = EmberObject.extend({
			fetchAllActivities: function() { return ACTIVITIES[0]}
		});
		this.set("model", model.create(TEST_SERVICE));

		await renderComponent();

		assert.equal(activities.numEntries, 4, 'Service activities are displayed successfully');
	});

	// 3. Lazy loading
	test('it should display list of activities with lazy loading', async function (assert) {
		let model = EmberObject.extend({
			fetchAllActivities: function() { return ACTIVITIES[1] }
		});
		this.set("model", model.create(TEST_SERVICE));

		await renderComponent();

		let container = this.element.querySelector('.itom_service_activities');
		container.scrollTop = container.scrollHeight - 50;

		await activities.scrollList();
		let loader = await find('.infinity-loader');
		await loader?.scrollIntoView();

		assert.ok(activities.lazyLoaderExist, 'Loader is displayed');
	});
});
