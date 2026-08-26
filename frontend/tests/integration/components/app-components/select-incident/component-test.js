import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setupMirage } from 'ember-cli-mirage/test-support';

import {
	setupSinonSandbox
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import SELECT_INCIDENT from 'freshservice/tests/pages/components/app-components/select-incident';
import {NON_PIR_SEARCH_QUERY, NON_PIR_QUERY_HASH} from 'freshservice/constants/post-incident-reports/list';

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
};

module('integration | component | app-components | select-incident', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {

		stubCurrentAccount(STUB_ACCOUNT);

		setProperties(this, {
		  store: this.owner.lookup('service:store'),
			selectedIncident: null,
			dangerFlash: spyFlashMessage('danger'),
			nonPirQueryHash: NON_PIR_QUERY_HASH,
			nonPirSearchQuery: NON_PIR_SEARCH_QUERY
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});

	const renderComponent = async () => {
		await render(hbs`
	  <AppComponents::SelectIncident
			@filter = {{this.nonPirQueryHash}}
			@searchQuery = {{this.nonPirSearchQuery}}
			@object={{this}}
			@property={{"selectedIncident"}} />
    `);
	};

	const renderComponentWithCallback = async () => {
		await render(hbs`
	  <AppComponents::SelectIncident
			@filter = {{this.nonPirQueryHash}}
			@searchQuery = {{this.nonPirSearchQuery}}
			@object={{this}}
			@property={{"selectedIncident"}}
			@onIncidentSelect={{this.onIncidentSelect}} />
    `);
	};

  test('should list the recent incidents and by selecting should set the passed "selectedIncident" property if we dont pass onIncidentSelect', async function (assert) {

    this.server.createList('ticket', 5, {type: 'Incident'});

    const selectedIncident = await this.store.findRecord('ticket', 2);

		await renderComponent();

		assert.equal(SELECT_INCIDENT.items.length, 5, '5 rows of incidents is rendered successfully');
    assert.equal(SELECT_INCIDENT.items.objectAt(0).displayId.text, '#INC-1', 'Incident with display id #INC-1 is displayed');

		await SELECT_INCIDENT.items.objectAt(1).select.click();

		assert.equal(this.selectedIncident.id, selectedIncident.id, 'By selecting the second incident item in the list, the passed property will be set to the passed object');
	});

	test('should list the recent incidents and by selecting should callback the onIncidentSelect callback if we pass it', async function (assert) {

    this.server.createList('ticket', 5, {type: 'Incident'});

    const selectedIncident = await this.store.findRecord('ticket', 2);

		assert.expect(3);

    this.onIncidentSelect = function(object, property, value) {
			assert.equal(object, this, 'Passed argument "object" is given as parameter to the callback function');
			assert.equal(property, 'selectedIncident', 'Passed argument "property" is given as parameter to the callback function');
		  assert.equal(value.id, selectedIncident.id, 'By selecting the second incident item in the list it passes as argument in onIncidentSelect callback');
    }.bind(this);

		await renderComponentWithCallback();

		await SELECT_INCIDENT.items.objectAt(1).select.click();
	});

	test('search for specific term in the tickets list', async function (assert) {
    this.server.createList('ticket', 5, {type: 'Incident'});

		await renderComponent();

		await SELECT_INCIDENT.searchInput.fillIn('Response');

		assert.equal(SELECT_INCIDENT.items.length, 1, '1 row of incidents is rendered successfully after searching for the term');
	});

	test('Error handling scenario for ticket list api', async function (assert) {
		this.server.get("/api/_/tickets", { errors: ["Error"] }, 500);

		await renderComponent();

		assert.ok(
			this.dangerFlash.calledWith(t('fs.errors.something_went_wrong')),
			'Shown toaster message if there is BE Error for ticket list api'
		);
		assert.notOk(SELECT_INCIDENT.searchInput.isPresent, 'Incident search field is not present if ticket list pi throws error');
	});

	test('Error handling scenario for ticket search api', async function (assert) {
		this.server.get("/api/_/search/tickets_global_search", { errors: ["Error"] }, 500);

    this.server.createList('ticket', 5, {type: 'Incident'});

		await renderComponent();

		await SELECT_INCIDENT.searchInput.fillIn('Response');

		assert.ok(
			this.dangerFlash.calledWith(t('fs.errors.something_went_wrong')),
			'Shown toaster message if there is BE Error for ticket search api'
		);
	});
});
