import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setupMirage } from 'ember-cli-mirage/test-support';

import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import SELECT_MAJOR_INCIDENT from 'freshservice/tests/pages/components/module-pir/select-major-incident';

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
};

module('integration | component | module-pir/select-major-incident', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {

		stubCurrentAccount(STUB_ACCOUNT);

		const sinon = getSinonContext();
		const router = this.owner.lookup('service:router');

		setProperties(this, {
			sinon,
			router,
			onCloseModal: sinon.stub(),
			dangerFlash: spyFlashMessage('danger'),
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});

	const renderComponent = async () => {
		await render(hbs`
		<ModulePir::SelectMajorIncident
			@toggleModal	= {{true}}
			@onCloseModal	= {{this.onCloseModal}}/>
    `);
	};

	test('it renders the create side modal with disabled proceed button', async function (assert) {

		await renderComponent();

		assert.equal(SELECT_MAJOR_INCIDENT.title.text, t('fs.post_incident_report.new.select_major_incident'), 'Create side modal is opened and title is rendered successfully');
    assert.ok(SELECT_MAJOR_INCIDENT.footer.proceed.isDisabled, 'Proceed button in the footer is disabled if no major incidents are selected in the list');
	});

  test('should traverse to pir new page after clicking on proceed by selecting a major incident', async function (assert) {
		this.sinon.stub(this.router, 'transitionTo');

    this.server.createList('ticket', 5, {type: 'Major Incident'});

		await renderComponent();

		await SELECT_MAJOR_INCIDENT.content.selectMajorIncident.items.objectAt(1).select.click();

		await SELECT_MAJOR_INCIDENT.footer.proceed.click();

		assert.ok(this.router.transitionTo.calledWith('tickets.show.post-incident-report.new', 2), 'By selecting the second MI item in the list it navigated to new PIR page');
	});

	test('Clicking cancel should close the side modal', async function (assert) {
    this.server.createList('ticket', 5, {type: 'Major Incident'});

		await renderComponent();

		await SELECT_MAJOR_INCIDENT.footer.cancel.click();

		assert.notOk(SELECT_MAJOR_INCIDENT.isPresent, 'Side modal is closed after clicking cancel button');
	});
});
