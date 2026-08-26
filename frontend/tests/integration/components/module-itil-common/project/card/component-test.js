import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import issue from 'freshservice/mirage/fixtures/freshrelease/issues';
import projects from 'freshservice/mirage/fixtures/freshrelease/projects';
import ProjectCardPage from 'freshservice/tests/pages/projects/association-project-card';

const FR_NATIVE_ACCOUNT = {
	installedApps: {
		freshrelease: { domain: 'localhost.freshrelease-dev.com' }
	},
	features: ['freshrelease']
};

module('Integration | Component | module-itil-common/project/card', function(hooks) {
  setupRenderingTest(hooks);

	hooks.beforeEach(function (){
		stubCurrentUser({ privileges: ['view_projects'] })
		this.setProperties({
			associateDelete: () => {},
			cardConfig: { showDeleteBtn: true}
		});
	});

  test('should render associated card', async function(assert) {
		this.setProperties({
			item: Object.assign({}, issue, { projectName: projects[0].name })
		})
    await render(hbs`<ModuleItilCommon::Project::Card
			@model = {{this.item}}
			@modelName = 'project-task'
			@deleteAssociateItem = {{fn this.associateDelete 'project-task' this.item}}
			@config = {{this.cardConfig.showDeleteBtn}}/>`);

		assert.true(ProjectCardPage.isCardPresent)
  });

	test('should render new gen link for the project and task if new gen pm', async function(assert) {
		this.setProperties({
			item: Object.assign({}, issue, { projectName: projects[0].name })
		})
    await render(hbs`<ModuleItilCommon::Project::Card
			@model = {{this.item}}
			@modelName = 'project-task'
			@deleteAssociateItem = {{fn this.associateDelete 'project-task' this.item}}
			@config = {{this.cardConfig.showDeleteBtn}}/>`);

		assert.equal(ProjectCardPage.taskCard.projectLink, '/a/project_management/ws/NARSP');
		assert.equal(ProjectCardPage.taskCard.taskLink, '/a/project_management/ws/NARSP/tasks/NARSP-2');
  });

	test('should render project and task link computed with native freshrelease domain if native(V2) integration enabled', async function(assert) {
		stubCurrentAccount(FR_NATIVE_ACCOUNT)
		this.setProperties({
			item: Object.assign({}, issue, { projectName: projects[0].name })
		})
    await render(hbs`<ModuleItilCommon::Project::Card
			@model = {{this.item}}
			@modelName = 'project-task'
			@deleteAssociateItem = {{fn this.associateDelete 'project-task' this.item}}
			@config = {{this.cardConfig.showDeleteBtn}}/>`);

		assert.equal(ProjectCardPage.taskCard.projectLink, `http://${FR_NATIVE_ACCOUNT.installedApps.freshrelease.domain}/ws/NARSP`);
		assert.equal(ProjectCardPage.taskCard.taskLink, `http://${FR_NATIVE_ACCOUNT.installedApps.freshrelease.domain}/ws/NARSP/tasks/NARSP-2`);
  });

	test('should render the project card for freshrelease native(V2)', async function(assert) {
		stubCurrentAccount(FR_NATIVE_ACCOUNT)
		this.setProperties({
			item: projects[0]
		})
    await render(hbs`<ModuleItilCommon::Project::Card
			@model = {{this.item}}
			@modelName = 'project'
			@deleteAssociateItem = {{fn this.associateDelete 'project' this.item}}
			@config = {{this.cardConfig.showDeleteBtn}}/>`);

		assert.equal(ProjectCardPage.projectCard.link, `http://${FR_NATIVE_ACCOUNT.installedApps.freshrelease.domain}/ws/NARSP`);
  });
});
