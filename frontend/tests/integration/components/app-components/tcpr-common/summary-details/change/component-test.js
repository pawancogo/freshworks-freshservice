import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import {
	setupSinonSandbox, getSinonContext
} from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import ChangeSummary from 'freshservice/tests/pages/components/app-components/tcpr-common/summary-details/change';

module(
	'Integration | Component | app-components/tcpr-common/summary-details/change',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.moduleFieldsService = this.owner.lookup('service:moduleFields');
			this.server.createList('service', 4, {
				name: 'sample service'
			});
			const changeMR = this.server.create('change', { name: 'sample changes', description: 'Sample description', status: 1 });
			this.server.fieldsConfig = { renderCustomFields: true };
			this.changeModel = await this.store.findRecord('change', changeMR.id);
			this.sinon = getSinonContext();
			this.setLoading = () => {/*do nothing*/ };

			let changeFormFields = await this.store.findAll('change-form-field');

			this.options = {
				formFields: changeFormFields
			};

			//load agents
			const agentsGroups = this.owner.lookup('service:agents-groups');
			await agentsGroups.taskInstance;
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.owner.unregister('service:moduleFields');
		});

		async function renderComponent() {
			await render(hbs`
      <AppComponents::TcprCommon::SummaryDetails::Change
        @model={{this.changeModel}}
        @options={{this.options}}
        @setLoading={{this.setLoading}}
      />`);
		}

		test('it renders', async function (assert) {
			await renderComponent();

			assert.equal(ChangeSummary.fieldsSection.fields.objectAt(0).label.text, 'Status:', 'Status Field label is rendered');
			assert.equal(ChangeSummary.fieldsSection.fields.objectAt(0).value.text, 'Open', 'Status Field value "Open" is rendered');
			assert.equal(ChangeSummary.fieldsSection.fields.length, 7, 'Total 7 properties for change model is rendered');

			assert.equal(ChangeSummary.services.objectAt(0).text, 'sample service', 'Service name "sample service" in the services list is rendered');
			assert.equal(ChangeSummary.services.length, 4, 'Total 4 services are rendered');

			assert.equal(ChangeSummary.planningFields.objectAt(0).name.text, 'Reason for Change', 'Planning field "Reson for change" is rendered');
			assert.equal(ChangeSummary.planningFields.length, 6, 'Total 6 planning fields are rendered');
		});

		test('should throw something went wrong message if services gives error', async function (assert) {
			let failureToastrSpy = spyFlashMessage("danger");
			let EXPECTED_TOASTR_MSG = t("fs.errors.something_went_wrong");

			this.server.get('/api/_/changes/1/assets', () => {
				return { errors: [{ field: 'unknown', code: 'unknown_error' }] };
			}, 500);

			await renderComponent();
			assert.equal(ChangeSummary.fieldsSection.fields.length, 7, 'Total 7 properties for change model is rendered');
			assert.ok(failureToastrSpy.calledWith(EXPECTED_TOASTR_MSG), "Expected failure toastr as assets api throws 500");
		});

		test('should throw something went wrong message if planning fields gives error', async function (assert) {
			let failureToastrSpy = spyFlashMessage("danger");
			let EXPECTED_TOASTR_MSG = t("fs.errors.something_went_wrong");

			this.server.get('/api/_/changes/1/planning-fields', () => {
				return { errors: [{ field: 'unknown', code: 'unknown_error' }] };
			}, 500);

			await renderComponent();
			assert.equal(ChangeSummary.fieldsSection.fields.length, 7, 'Total 7 properties for change model is rendered');
			assert.ok(failureToastrSpy.calledWith(EXPECTED_TOASTR_MSG), "Expected failure toastr as planning-fields api throws 500");
		});
	}
);
