import Service from '@ember/service';
import NewProject from 'freshservice/tests/pages/projects/new-project';

import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

const STUB_FETCH_SERVICE_FOR_SINON =  Service.extend({
	request(path) {
		if(path.indexOf('freshrelease/settings/slack-channels') !== -1) {
			return {"collab_enabled":true, "slack_channels":[]};
		}
		if(path.indexOf('freshrelease/settings/list_project_templates') !== -1) {
			return { meta: {total: 0, total_page: 0}, projects: [] }
		}
	},
});

module('Integration | Component | module-itil-common/project/new-project', function(hooks) {
  setupRenderingTest(hooks);
	setupSinonSandbox(hooks, );
	hooks.beforeEach(function (){
		let moment = this.owner.lookup('service:moment');
		let defaultSelectedOptions = {
			"name": '',
			"startDate": moment.moment(),
			"projectCategory": "1",
			"publicWorkspace": "1",
			"endDate": moment.moment().add(10, 'days').format('YYYY-MM-DD')
		};
		this.set('defaultConfig', defaultSelectedOptions)
	});

	hooks.after(function () {
		this.owner.destroy('service:moment');
		this.owner.destroy('service:fetch');
	});

	test('it should call to fetch the slack channels', async function(assert) {
		this.owner.register('service:fetch', STUB_FETCH_SERVICE_FOR_SINON);
		let fetchService = this.owner.lookup('service:fetch');
		let sinon = getSinonContext();
		let spy = sinon.spy(fetchService, 'request')
		stubCurrentAccount({cloudType: { name: "ESM" }});
    await render(hbs`<div id="association-form-footer"></div>
			<ModuleItilCommon::Project::NewProject @config = {{this.defaultConfig}} @footerTargetId="association-form-footer"/>
		`);

		assert.equal(spy.getCalls()[0].args[0], 'freshrelease/settings/slack-channels');
		assert.equal(spy.getCalls()[0].args[1].method, 'GET');
  });

  test('it should fetch business templates for ESM cloud type account', async function(assert) {
		this.owner.register('service:fetch', STUB_FETCH_SERVICE_FOR_SINON);
		let fetchService = this.owner.lookup('service:fetch');
		let sinon = getSinonContext();
		let spy = sinon.spy(fetchService, 'request')
		stubCurrentAccount({isEsmCloudType: true});
    await render(hbs`<div id="association-form-footer"></div>
			<ModuleItilCommon::Project::NewProject @config = {{this.defaultConfig}} @footerTargetId="association-form-footer"/>
		`);

		await NewProject.openTemplateSearchDropdown();
		let templateSpyCall = spy.getCalls()[1]
		assert.true(templateSpyCall.firstArg.indexOf('scope=business_templates') !== -1, 'should call with business_templates scope');
  });

	test('it should fetch business templates for business user', async function(assert) {
		this.owner.register('service:fetch', STUB_FETCH_SERVICE_FOR_SINON);
		stubCurrentUser({isBusinessAgent: true});
		let fetchService = this.owner.lookup('service:fetch');
		let sinon = getSinonContext();
		let spy = sinon.spy(fetchService, 'request')

    await render(hbs`<div id="association-form-footer"></div>
			<ModuleItilCommon::Project::NewProject @config = {{this.defaultConfig}} @footerTargetId="association-form-footer"/>
		`);

		await NewProject.openTemplateSearchDropdown();
		let templateSpyCall = spy.getCalls()[1]
		assert.true(templateSpyCall.firstArg.indexOf('scope=business_templates') !== -1, 'should call with business_templates scope');
  });

	test('it should fetch templates if not essentials and business user', async function(assert) {
		this.owner.register('service:fetch', STUB_FETCH_SERVICE_FOR_SINON);

		let fetchService = this.owner.lookup('service:fetch');
		let sinon = getSinonContext();
		let spy = sinon.spy(fetchService, 'request')

    await render(hbs`<div id="association-form-footer"></div>
			<ModuleItilCommon::Project::NewProject @config = {{this.defaultConfig}} @footerTargetId="association-form-footer"/>
		`);

		await NewProject.openTemplateSearchDropdown();
		let templateSpyCall = spy.getCalls()[1]
		assert.true(templateSpyCall.firstArg.indexOf('scope=business_templates') === -1, 'should not call with business_templates scope');
		assert.true(templateSpyCall.firstArg.indexOf('scope=templates') !== -1, 'should call with business_templates scope');
  });

  test('should not show product category if cloud type is esm', async function(assert) {
	this.owner.register('service:fetch', STUB_FETCH_SERVICE_FOR_SINON);
	stubCurrentAccount({ isEsmCloudType: true });
	await render(hbs`<div id="association-form-footer"></div>
			<ModuleItilCommon::Project::NewProject @config = {{this.defaultConfig}} @footerTargetId="association-form-footer"/>
		`);
	assert.dom('.project-category--wrap').isNotVisible('Confirmation modal is hidden');
  });
});
