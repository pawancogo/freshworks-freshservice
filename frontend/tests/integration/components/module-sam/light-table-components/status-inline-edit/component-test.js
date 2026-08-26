import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import hbs from 'htmlbars-inline-precompile';
import sams from 'freshservice/mirage/fixtures/sams';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import samList from 'freshservice/tests/pages/components/module-sam/sam-list';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import moduleSamData from 'freshservice/mirage/constants/module-sam';

// Freshservice details from sams fixture is used here
const FRESHSERVICE = sams.find((app) => app.id === 2);

const MANAGED_ID = 3;
const IGNORED_ID = 2;
const RESTRICTED_INDEX = 0;

module('Integration | Component | module-sam | light-table-components | status-inline-edit', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function() {
		let store = this.owner.lookup('service:store');
		this.model = store.createRecord('sam', FRESHSERVICE);

		let row = {
			content : this.model
		}
		this.set('row', row);
	});

	test('it should render the staus when status id is passed', async function(assert) {
		stubCurrentUser(moduleSamData.MANAGE_CI_STUB_USER);
		this.set('statusId', MANAGED_ID);

		await render(hbs`<ModuleSam::LightTableComponents::StatusInlineEdit
			@value={{this.statusId}}
		/>`);

		assert.equal(samList.inlineStatusText, this.intl.t('fs.applications.list.status_map.managed'));
	});

	test('setting a different status value should reflect properly in the component', async function(assert) {
		stubCurrentUser(moduleSamData.MANAGE_CI_STUB_USER);

		this.set('statusId', MANAGED_ID);

		await render(hbs`<ModuleSam::LightTableComponents::StatusInlineEdit
			@value={{this.statusId}}
			@row={{this.row}}
		/>`);

		await samList.formUtils.selectSingle('status-inline-wrapper', RESTRICTED_INDEX);

		assert.equal(samList.inlineStatusText, this.intl.t('fs.applications.list.status_map.restricted'));
	});

	test('it should show error toastr message and rollback in error scenario', async function(assert) {
		stubCurrentUser(moduleSamData.MANAGE_CI_STUB_USER);

		let errorFlashSpy = spyFlashMessage('danger');
		this.set('statusId', MANAGED_ID);

		// This is done to make sure that ember does not consider the model as new
		this.model.save();

		// Mocking the api to throw error
		this.server.post('/applications/:id', () => {

			return {
				errors: [{}]
			};

		}, 500);

		await render(hbs`<ModuleSam::LightTableComponents::StatusInlineEdit
			@value={{this.statusId}}
			@row={{this.row}}
		/>`);

		await samList.formUtils.selectSingle('status-inline-wrapper', RESTRICTED_INDEX);

		assert.ok(await errorFlashSpy.calledOnce);
		assert.equal(samList.inlineStatusText, this.intl.t('fs.applications.list.status_map.managed'));
	});

	test('Status cell cannot be editable if current user has mange_ci privilege', async function(assert) {
		stubCurrentUser(moduleSamData.VIEW_CI_STUB_USER);

		await render(hbs`<ModuleSam::LightTableComponents::StatusInlineEdit
			@value={{this.statusId}}
			@row={{this.row}}
		/>`);
		assert.dom('[data-test-field-name="status-inline-wrapper"]').hasClass('no-link');
	});

	test('Status cell can be editable if current user has mange_ci privilege', async function(assert) {
		stubCurrentUser(moduleSamData.MANAGE_CI_STUB_USER);

		await render(hbs`<ModuleSam::LightTableComponents::StatusInlineEdit
			@value={{this.statusId}}
			@row={{this.row}}
		/>`);
		assert.dom('[data-test-field-name="status-inline-wrapper"]').doesNotHaveClass('no-link');
	});

	test('it should show error toaster message and rollback when we change the status of the restrcited saas software status from ignore', async function(assert) {
		stubCurrentUser(moduleSamData.MANAGE_CI_STUB_USER);

		let errorFlashSpy = spyFlashMessage('danger');
		this.set('statusId', IGNORED_ID);

		// This is done to make sure that ember does not consider the model as new
		this.model.save();

		await render(hbs`<ModuleSam::LightTableComponents::StatusInlineEdit
			@value={{this.statusId}}
			@row={{this.row}}
		/>`);

		await samList.formUtils.selectSingle('status-inline-wrapper', MANAGED_ID);

		assert.ok(await errorFlashSpy.calledOnce, 'Error toaster message is displayed as expected');
		assert.equal(samList.inlineStatusText, this.intl.t('fs.applications.list.status_map.ignored'));
	});
});
