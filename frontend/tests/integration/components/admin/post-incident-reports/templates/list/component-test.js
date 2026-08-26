import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { set } from '@ember/object';
import { setProperties } from '@ember/object';
import workspace from 'freshservice/utils/workspace';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { t } from 'ember-intl/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import list from 'freshservice/tests/pages/components/admin/post-incident-report/templates/list';
import createModal from 'freshservice/tests/pages/components/admin/post-incident-report/templates/create-modal';

const TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8,
};

module(
	'Integration | Component | Admin | post-incident-report/templates/list',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);

		async function renderComponent() {
			return render(hbs`<Admin::PostIncidentReports::Templates::List />`);
		}

		hooks.beforeEach(async function () {
			stubCurrentAccount(TEST_ACCOUNT);
			stubRouter();

			this.store = this.owner.lookup('service:store');
			this.router = this.owner.lookup('service:router');
			set(this, 'sinon', getSinonContext());
			this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');

			await this.store.findAll('workspace');
			let templates = this.server.createList('post-incident-report-template', 3);
			let sortedTemplates = templates.sort((a, b) => a.title.localeCompare(b.title));

			setProperties(this, {
				templates: sortedTemplates,
				successFlash: spyFlashMessage('success'),
				dangerFlash: spyFlashMessage('danger'),
			});
		});

		test('it renders', async function (assert) {
			await renderComponent();
			assert.ok(list.pirTemplatesListPage.isVisible, 'Component is visible');
		});

		module('Rendering', function (hooks) {
			hooks.beforeEach(async function () {
				await renderComponent();
			});

			test('it should render post-incident-report templates list page', async function (assert) {
				let template =
					list.pirTemplatesListPage.contentList.cardListItem.objectAt(0);
				assert.ok(
					list.pirTemplatesListPage.pageSubheader.isVisible,
					'Page subheader is visible'
				);
				assert.equal(
					list.pirTemplatesListPage.pageSubheader.title.text,
					t('fs.post_incident_report.manage.title'),
					'Page subheader text is correct'
				);
				assert.ok(
					list.pirTemplatesListPage.pageSubheader.newTemplateBtn.isVisible,
					'New template button is visible'
				);
				assert.equal(
					list.pirTemplatesListPage.contentList.cardListItem.length,
					3,
					'All post-incident-report templates are rendered'
				);
				assert.ok(template.toggle.isVisible, 'Template toggle is visible');
				assert.equal(
					template.details.titleContainer.text,
					this.templates[0].title,
					'Template title is correct'
				);
				assert.equal(
					template.details.info.createdBy.text,
					this.templates[0].createdBy.name,
					'Template created by is correct'
				);
				await template.click();
				assert.ok(template.actions.isVisible, 'Actions are visible on hover');
				assert.ok(template.actions.edit.isVisible, 'Edit action is visible');
				assert.ok(
					template.actions.actionsDropdown.isVisible,
					'Actions dropdown is visible'
				);
				await template.actions.actionsDropdown.trigger.click();
				assert.notOk(
					template.actions.actionsDropdown.markAsPrimary.isVisible,
					'Mark as primary action is not visible for disabled template'
				);
				assert.ok(
					template.actions.actionsDropdown.export.isVisible,
					'Export action is visible'
				);
				assert.ok(
					template.actions.actionsDropdown.delete.isVisible,
					'Delete action is visible'
				);
			});

			test('it should open create sidemodal once we click new template button', async function (assert) {
				await list.pirTemplatesListPage.pageSubheader.newTemplateBtn.click();

				assert.ok(
					createModal.isVisible,
					'Create Template Side modal is opened after clicking new template button'
				);
			});
		});

		module('Edit Template', function (hooks) {
			hooks.beforeEach(async function () {
				await renderComponent();
				this.template =
					list.pirTemplatesListPage.contentList.cardListItem.objectAt(0);
			});

			test('it should edit template', async function (assert) {
				const href = this.template.actions.edit.href.replace(
					/^.*\/tests\/index.html/,
					''
				);
				assert.equal(
					href,
					`/a/admin/post-incident-reports/templates/${this.templates[0].id}/edit`,
					'Edit template link is correct'
				);
			});
		});

		module('Clone Template', function (hooks) {
			hooks.beforeEach(async function () {
				await renderComponent();
				this.template =
					list.pirTemplatesListPage.contentList.cardListItem.objectAt(0);
			});

			test('it should clone template', async function (assert) {
				await this.template.click();
				await this.template.actions.actionsDropdown.trigger.click();
				const href = this.template.actions.actionsDropdown.clone.href.replace(
					/^.*\/tests\/index.html/,
					''
				);
				assert.equal(
					href,
					`/a/admin/post-incident-reports/templates/${this.templates[0].id}/clone`,
					'Clone template link is correct'
				);
			});
		});

		module('Toggle State', function (hooks) {
			hooks.beforeEach(async function () {
				await renderComponent();
				this.template =
					list.pirTemplatesListPage.contentList.cardListItem.objectAt(2);
			});

			test('it should toggle template state', async function (assert) {
				let templateTitleBeforeEnable =
					this.template.details.titleContainer.text;

				assert.notOk(
					this.template.toggle.input.checked,
					'Template is disabled by default'
				);
				await this.template.toggle.input.click();
				assert.ok(
					this.successFlash.calledWith(
						t('fs.post_incident_report.templates.toggle.enable_success')
					),
					'Template is enabled successfully'
				);
				let templateTitleAfterEnable =
					list.pirTemplatesListPage.contentList.cardListItem.objectAt(0).details
						.titleContainer.text;
				assert.equal(
					templateTitleBeforeEnable,
					templateTitleAfterEnable,
					'Template is moved to top after enabling'
				);
				await list.pirTemplatesListPage.contentList.cardListItem
					.objectAt(0)
					.toggle.input.click();
				list.pirTemplatesListPage.contentList.cardListItem.forEach(
					async (template) => {
						await template.toggle.input.click();
					}
				);
				let templateTitleBeforeDisable =
					list.pirTemplatesListPage.contentList.cardListItem.objectAt(0).details
						.titleContainer.text;
				await list.pirTemplatesListPage.contentList.cardListItem
					.objectAt(0)
					.toggle.input.click();
				let templateTitleAfterDisable =
					this.template.details.titleContainer.text;
				assert.ok(
					this.successFlash.calledWith(
						t('fs.post_incident_report.templates.toggle.disable_success')
					),
					'Template is disabled successfully'
				);
				assert.equal(
					templateTitleBeforeDisable,
					templateTitleAfterDisable,
					'Template is moved to bottom after disabling'
				);
			});

			test('it should handle errors when toggling state', async function (assert) {
				this.server.toggleTemplateError = true;
				await this.template.toggle.input.click();
				await this.template.toggle.input.click();
				assert.ok(
					this.dangerFlash.calledWith(t('fs.errors.something_went_wrong')),
					'Throw error when toggling state'
				);
			});
		});

		module('Mark as Primary', function (hooks) {
			hooks.beforeEach(async function () {
				await renderComponent();
				this.template =
					list.pirTemplatesListPage.contentList.cardListItem.objectAt(0);
			});

			test('it should mark template as primary', async function (assert) {
				await this.template.toggle.input.click();
				await this.template.actions.actionsDropdown.trigger.click();
				await this.template.actions.actionsDropdown.markAsPrimary.click();
				assert.ok(
					this.template.details.titleContainer.primaryBadge.isVisible,
					'Primary badge is visible'
				);
				assert.ok(
					this.successFlash.calledWith(
						t('fs.post_incident_report.templates.mark_as_primary_success', {
							itemTitle: this.templates[0].title,
						})
					),
					'Template is marked as primary successfully'
				);
				let primaryTemplateTitle = this.template.details.titleContainer.text;
				let secondaryTemplate =
					list.pirTemplatesListPage.contentList.cardListItem.objectAt(1);
				await secondaryTemplate.toggle.input.click();
				await secondaryTemplate.click();
				await secondaryTemplate.actions.actionsDropdown.trigger.click();
				await secondaryTemplate.actions.actionsDropdown.markAsPrimary.click();
				let secondaryTemplateTitleAfterMarkAsPrimary =
					this.template.details.titleContainer.text;
				assert.notEqual(
					primaryTemplateTitle,
					secondaryTemplateTitleAfterMarkAsPrimary,
					'Primary template is moved to top after marking as primary'
				);
			});

			test('it should handle errors when marking as primary', async function (assert) {
				this.server.markAsPrimaryError = true;
				await this.template.toggle.input.click();
				await this.template.actions.actionsDropdown.trigger.click();
				await this.template.actions.actionsDropdown.markAsPrimary.click();
				assert.ok(
					this.dangerFlash.calledWith(t('fs.errors.something_went_wrong')),
					'Throw error when marking as primary'
				);
			});
		});

		module('Delete Template', function (hooks) {
			hooks.beforeEach(async function () {
				await renderComponent();
				this.template =
					list.pirTemplatesListPage.contentList.cardListItem.objectAt(2);
			});

			test('it should delete template', async function (assert) {
				assert.equal(
					list.pirTemplatesListPage.contentList.cardListItem.length,
					3,
					'All post-incident-report templates are rendered'
				);
				await this.template.actions.actionsDropdown.trigger.click();
				await this.template.actions.actionsDropdown.delete.click();
				assert.ok(
					list.deleteConfirmationModal.isVisible,
					'Delete confirmation modal is visible'
				);
				await list.deleteConfirmationModal.cancelBtn.click();
				assert.notOk(
					list.deleteConfirmationModal.isVisible,
					'Delete confirmation modal is not visible'
				);
				await this.template.actions.actionsDropdown.trigger.click();
				await this.template.actions.actionsDropdown.delete.click();
				await list.deleteConfirmationModal.deleteBtn.click();
				assert.ok(
					this.successFlash.calledWith(
						t('fs.post_incident_report.templates.delete.success', {
							itemTitle: this.templates[2].title,
						})
					),
					'Template is deleted successfully'
				);
				assert.equal(
					list.pirTemplatesListPage.contentList.cardListItem.length,
					2,
					'All post-incident-report templates are rendered after delete'
				);
			});

			test('it should handle errors during template deletion', async function (assert) {
				this.server.deleteTemplateError = true;
				await this.template.actions.actionsDropdown.trigger.click();
				await this.template.actions.actionsDropdown.delete.click();
				await list.deleteConfirmationModal.deleteBtn.click();
				assert.ok(
					this.dangerFlash.calledWith(t('fs.errors.something_went_wrong')),
					'Throw error when deleting template'
				);
			});
		});

		module('Export Template', function (hooks) {
			hooks.beforeEach(async function () {
				await renderComponent();
				this.template =
					list.pirTemplatesListPage.contentList.cardListItem.objectAt(1);
			});

			test('it should export template', async function (assert) {
				await this.template.actions.actionsDropdown.trigger.click();
				await this.template.actions.actionsDropdown.export.click();
				assert.ok(
					this.successFlash.calledWith(
						t('fs.post_incident_report.templates.export_success', {
							itemTitle: this.templates[1].title,
						})
					),
					'Template is exported successfully'
				);
			});

			test('it should handle errors during template export', async function (assert) {
				this.server.exportTemplateError = true;
				await this.template.actions.actionsDropdown.trigger.click();
				await this.template.actions.actionsDropdown.export.click();
				assert.ok(
					this.dangerFlash.calledWith(t('fs.errors.something_went_wrong')),
					'Throw error when exporting template'
				);
			});
		});
	}
);
