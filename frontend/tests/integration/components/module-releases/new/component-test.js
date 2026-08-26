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
import NewRelease from 'freshservice/tests/pages/components/module-releases/new-release';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';
import { setupMirageTracker } from 'freshservice/tests/lib/utils';

const hasAllTypesOfFields = (assert) => {
	let assertions = [
		...NewRelease.allTypesOfFields.default, // 9
		...NewRelease.allTypesOfFields.custom, // 7
		...NewRelease.allTypesOfFields.additional, // 2
	];
	assertions.forEach((assertion) => assert.ok(assertion));
};

const MOCK_DATA = {
	newRelease: {
		subject: 'Test Subject',
		description: 'Test Description',
		customText: 'Custom text',
		customPara: 'Custom para'
	}
};

const TEST_ACCOUNT = {
	isSingleWsMode: true,
	isMultiWorkspaceMode: false,
	temp_features: [],
	features: ['cmdb']
};

const ESM_TEST_ACCOUNT = {
	features: ['itil_modules'],
	temp_features: [],
	isSingleWsMode: false,
	isMultiWorkspaceMode: true
};

const ESM_TEST_USER = {
	userData: {
		privileged_workspaces: { create_releases: [2, 3, 8, 11, 9, 12, 23] }
	}
};

async function renderComponent(){
	await render(hbs`
		{{!-- template-lint-disable block-indentation --}}
		<ModuleReleases::New />
	`);
}

module('Integration | Component | module-releases/new', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount(TEST_ACCOUNT);
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('agents');
	});

	test('Should be able to render New Release page elements & show all fields when new form is rendered', async function (assert) {
		assert.expect(2 + 18);

		this.server.fieldsConfig = { renderCustomFields: true };

		stubCurrentUser(PLAY_GOD_USER);

		await renderComponent();
		assert.ok(NewRelease.hasBreadCrumbs, 'Breadcrumbs is visible');
		assert.ok(NewRelease.hasNewReleaseForm, 'New Release form is visible');

		//Check all fields are rendered (Both default & custom fields)
		hasAllTypesOfFields(assert);
	});

	test('Should be able to save the new form when all the required fields are filled in new release page', async function (assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		stubCurrentUser(PLAY_GOD_USER);

		const successFlashSpy = spyFlashMessage('success');
		this.router = this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');

		await renderComponent();

		await NewRelease.fillSubject(MOCK_DATA.newRelease.subject);
		await NewRelease.fillDescription(MOCK_DATA.newRelease.description);
		await NewRelease.fillCustomTextField(MOCK_DATA.newRelease.customText);
		await NewRelease.fillCustomParaField(MOCK_DATA.newRelease.customPara);
		await NewRelease.toggleCustomCheckboxField()
		await NewRelease.saveBtn();

		assert.ok(successFlashSpy.calledOnce, 'Release is created');
		assert.ok(this.router.transitionTo.calledOnce);
		assert.ok(this.router.transitionTo.calledWithMatch('releases.show'), "Redirected to the ember release details page");
	});

	test('Should not show business agents in the new release form', async function (assert) {
		await this.store.findAll('workspace');

		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);

		await renderComponent();
		assert.notOk(await FormFields.checkIfOptionExists('responderId', 'Agent One'), 'Business agent not shown in agent dropdown in problem list page');
	});

	test('Should load different set of fields for different workspaces for release form fields', async function (assert) {
		this.server.get("/api/_/workspaces", async () => {
			return {
				workspaces: [{
					id: 2,
					name: 'IT',
					description: 'Manage IT',
					primary: false,
					state: 'active',
					preferences: { logo_id: 2 },
					template_type: 'it',
					agent_ids: [1],
					restricted: false,
					deletable_workspace: true,
					publishable_workspace: true
				},{
					id: 3,
					name: 'HR',
					description: 'Manage HR',
					primary: false,
					state: 'active',
					preferences: { logo_id: 3 },
					template_type: 'hr',
					agent_ids: [1],
					restricted: false,
					deletable_workspace: true,
					publishable_workspace: true
				}]
			};
		});

		setupMirageTracker(this.server);
		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);

		await this.store.findAll('workspace');

		await renderComponent();

		// update fieldsConfig to render workspace field
		this.server.fieldsConfig = {
			renderWorkspaceFields: true,
			multiWorkspace: true
		}

		await FormFields.selectSingle('workspaceId', '0');

		let requests = this.server.pretender.handledRequests.filter(x => x.url.includes('release_form_fields'));
		assert.equal(requests.length, 4);
		// global workspace contains 12 fields
		assert.equal(JSON.parse(requests[0].response).release_fields.length, 13);
		// it workspace contains 20 fields
		assert.equal(JSON.parse(requests[2].response).release_fields.length, 21);
	});
});
