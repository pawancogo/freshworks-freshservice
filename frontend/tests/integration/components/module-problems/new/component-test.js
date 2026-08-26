import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import NewProblem from 'freshservice/tests/pages/components/module-problems/new-problem';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

const hasAllTypesOfFields = (assert) => {
	let assertions = [
		...NewProblem.allTypesOfFields.default,
		...NewProblem.allTypesOfFields.custom,
		...NewProblem.allTypesOfFields.additional,
	];
	assertions.forEach((assertion) => assert.ok(assertion));
};

const MOCK_DATA = {
	newProblem: {
		requesterId: 'support@freshservice.com',
		searchReqText: 'support',
		subject: 'Test Subject',
		description: 'Test Description',
		customText: 'Custom text',
		customPara: 'Custom para'
	}
};

const MOCK_ERRORS = {
	SERVER_ERROR: { status: '500' }
};

const TEST_ACCOUNT = {
	isSingleWsMode: true,
	isMultiWorkspaceMode: false,
	features: ['cmdb', 'itil_modules'],
	temp_features: [],
};

const ESM_TEST_ACCOUNT = {
	features: ['itil_modules'],
	temp_features: [],
	isSingleWsMode: false,
	isMultiWorkspaceMode: true
};

const ESM_TEST_USER = {
	userData: {
		privileged_workspaces: { create_problems: [8, 11, 9, 12, 23] }
	}
};
async function renderComponent(){
	await render(hbs`<ModuleProblems::New />`);
}

module('Integration | Component | module-problems/new', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('agents');
	});

	test('Should be able to render New ticket page elements & show all fields when new form is rendered', async function (assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(PLAY_GOD_USER);
		await renderComponent();

		assert.ok(NewProblem.hasBreadCrumbs, 'Breadcrumbs is visible');
		assert.ok(NewProblem.hasNewProblemForm, 'New Problem form is visible');

		//Check all fields are rendered (Both default & custom fields)
		hasAllTypesOfFields(assert);
	});

	test('Check Due_by field value is prefilled with 2 days from today', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(PLAY_GOD_USER);
		const moment = this.owner.lookup('service:moment');
		const EXPECTED_DATE = moment.moment().add(2, 'days');

		await renderComponent();

		let dueByField = await FormFields.getDataForField('dueBy', true);

		assert.equal(dueByField.selected[0], EXPECTED_DATE.format("DD MMM, YYYY"), 'DueBy field is prefilled with 2 days from today');
	});

	test('Verify default values pre filled in the problem form', async function (assert) {
		await renderComponent();

		let statusField = await FormFields.getDataForField('status', true);
		assert.equal(statusField.selected, 'Open', '[Status] field is selected with default value - Open');

		let priorityField = await FormFields.getDataForField('priority', true);
		assert.equal(priorityField.selected, 'Low', '[Priority] field is selected with default value - Low');

		let impactField = await FormFields.getDataForField('impact', true);
		assert.equal(impactField.selected, 'Low', '[Impact] field is selected with default value - Low');
	});

	test('All required fields have * on the label', async function (assert) {
		this.server.fieldsConfig = {
			overrideFieldConfig: {
				requester: { required: true },
				subject: { required: true },
				description: { required: true },
				planned_start_date: { required: true },
				planned_end_date: { required: true },
				status: { required: true },
				priority: { required: true },
				group: { required: true },
				agent: { required: true },
				department: { required: true }
			}
		};

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(PLAY_GOD_USER);
		await renderComponent();

		assert.equal(NewProblem.visibleRequiredFieldLabels.length, 10, '10 required fields are marked as required');
	});

	test('Should be able to select requester in new form via search', async function (assert) {
		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newProblem.searchReqText, '0')

		assert.ok(NewProblem.requesterInputText.includes(MOCK_DATA.newProblem.requesterId));
	});

	test('Should be able to save the new form when all the required fields are filled', async function (assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(PLAY_GOD_USER);
		const successFlashSpy = spyFlashMessage('success');
		this.router = this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');

		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId',MOCK_DATA.newProblem.requesterId, '0');
		await NewProblem.fillSubject(MOCK_DATA.newProblem.subject);
		await NewProblem.fillDescription(MOCK_DATA.newProblem.description);
		await NewProblem.fillCustomTextField(MOCK_DATA.newProblem.customText);
		await NewProblem.fillCustomParaField(MOCK_DATA.newProblem.customPara);
		await NewProblem.toggleCustomCheckboxField();
		await NewProblem.saveBtn();

		assert.ok(successFlashSpy.calledOnce, 'Problem is created');
		assert.ok(this.router.transitionTo.calledOnce);
		assert.ok(
			this.router.transitionTo.calledWithMatch('problems.show',),
			"Redirected to the ember problem details page"
		);
	});

	test('Verify new problem form submit failure case - (Server Error)', async function (assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(PLAY_GOD_USER);
		const dangerFlashSpy = spyFlashMessage('danger');

		// Mocking the api to throw error
		this.server.post('/api/_/problems', { errors: [MOCK_ERRORS.SERVER_ERROR] }, 500);
		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId',MOCK_DATA.newProblem.requesterId, '0');
		await NewProblem.fillSubject(MOCK_DATA.newProblem.subject);
		await NewProblem.fillDescription(MOCK_DATA.newProblem.description);
		await NewProblem.fillCustomTextField(MOCK_DATA.newProblem.customText);
		await NewProblem.fillCustomParaField(MOCK_DATA.newProblem.customPara);
		await NewProblem.toggleCustomCheckboxField();
		await NewProblem.saveBtn();

		assert.ok(dangerFlashSpy.calledOnce, 'Problem creation failed with server error, as expected, with 500');
	});

	test('Verify required for closure field have * on the top, when we change status to closed', async function (assert) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			overrideFieldConfig: {
				requester: { required: true },
				subject: { required: true },
				description: { required: true },
				planned_start_date: { required: true },
				planned_end_date: { required: true },
				status: { required: true },
				priority: { required: true },
				group: { required: true },
				agent: { required: true },
				department: { required: true },
				category: { required_for_closure: true }
			}
		};

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(PLAY_GOD_USER);
		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId',MOCK_DATA.newProblem.requesterId, '0');
		await NewProblem.fillSubject(MOCK_DATA.newProblem.subject);
		await NewProblem.fillDescription(MOCK_DATA.newProblem.description);
		await NewProblem.fillCustomTextField(MOCK_DATA.newProblem.customText);

		assert.equal(NewProblem.visibleRequiredFieldLabels.length, 10, '10 required fields are marked as required');
		await FormFields.selectSingle('status', '2');
		assert.equal(NewProblem.visibleRequiredFieldLabels.length, 11, '11 required fields are marked as required including required for closure field');
	});

	test('All the required fields must be filled before form submit else it throws error', async function (assert) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			overrideFieldConfig: {
				subject: { required: true },
				description: { required: true },
				custom_text: { required: true }
			}
		}

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(PLAY_GOD_USER);
		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId',MOCK_DATA.newProblem.requesterId, '0');
		await NewProblem.fillSubject(MOCK_DATA.newProblem.subject);
		await NewProblem.fillDescription(MOCK_DATA.newProblem.description);
		await NewProblem.saveBtn();

		assert.ok(NewProblem.hasCustomTextError, 'Required field error is visible');
	});

	test('Should not show business agents in the new problem form', async function (assert) {
		await this.store.findAll('workspace');

		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);

		await renderComponent();
		assert.notOk(await FormFields.checkIfOptionExists('responderId', 'Agent One'), 'Business agent not shown in agent dropdown in problem list page');
	});
});
