import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { t, setupIntl } from 'ember-intl/test-support';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import SampleRelatedIncidents from 'freshservice/tests/pages/components/admin/post-incident-report/templates/sample-related-incidents';

module(
	'Integration | Component | Admin | post-incident-report/templates/sample-related-incidents',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupIntl(hooks);

		async function renderComponent() {
			return render(hbs`<Admin::PostIncidentReports::Templates::SampleRelatedIncidents  @value={{this.value}} @onToggleRelatedIncident={{this.onToggleRelatedIncident}}/>`);
		}

		hooks.beforeEach(async function () {
			let sinon = getSinonContext();
			setProperties(this, {
				value: true,
				onToggleRelatedIncident: sinon.stub()
			});
		});

		test('it renders with the passed value', async function (assert) {
			await renderComponent();
			assert.equal(SampleRelatedIncidents.header.title.text, t('fs.tickets.post_incident_report.related_incidents'), 'Section title is visible');
			assert.true(SampleRelatedIncidents.header.toggle.isEnabled, 'Toggle is enabled since we passed true for toggle value');

			assert.equal(SampleRelatedIncidents.list.cardItem.length, 2, 'Sample records of 2 related incidents are visible');
		});

		test('check toggle change for related incident section', async function (assert) {
			set(this, 'value', false);

			await renderComponent();

			assert.false(SampleRelatedIncidents.header.toggle.isEnabled, 'Toggle is disabled initially since we passed false for toggle value');

			await SampleRelatedIncidents.list.cardItem.objectAt(1).cardInfo.subjectText.click();

			await SampleRelatedIncidents.header.toggle.click();

			assert.true(SampleRelatedIncidents.header.toggle.isEnabled, 'Toggle is enabled manually');
			assert.ok(this.onToggleRelatedIncident.calledWithExactly(true), 'Callback is called once toggle is changed');
		});
	}
);
