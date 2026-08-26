import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import CustomTemplateBanner from 'freshservice/tests/pages/components/module-tickets/post-incident-report/form/custom-template-banner';

module('Integration | Component | module-tickets/details/post-incident-report/form/custom-template-banner', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.sinon = getSinonContext()
		this.store = this.owner.lookup('service:store');
		this.server.createList('post-incident-report-template', 3, { title: 'pir', state: 1, contentHtml: 'Template' });
		this.pirTemplatesList = await this.store.findAll('post-incident-report-template', {
			adapterOptions: {
				workspaceId: 2
			}
		});
		this.selectedTemplate = this.pirTemplatesList.firstObject;
		this.setTemplateData = { perform: this.sinon.spy() }
	});

	async function renderComponentCustomTemplates() {
		await render(hbs`
			<ModuleTickets::Details::PostIncidentReport::Form::CustomTemplateBanner
					@templates={{this.pirTemplatesList}}
					@selectedTemplate={{this.selectedTemplate}}
					@setTemplateData={{this.setTemplateData}} />
			`);
	}

	test('it renders custom template banner', async function (assert) {
		await renderComponentCustomTemplates();

		assert.ok(
			CustomTemplateBanner.templateBanner.isVisible,
			'Custom Template selection banner is rendered'
		);
	});

	test('Changing the template should show confirmation popup and click save will call setTemplateData', async function (assert) {
		await renderComponentCustomTemplates();

		await CustomTemplateBanner.templateBanner.templatesSelect.trigger.click();

		assert.equal(CustomTemplateBanner.templateBanner.templatesSelect.list.items.length, 3, '3 post incident report templates with state enabled is listed');

		await CustomTemplateBanner.templateBanner.templatesSelect.list.items.objectAt(2).click();

		assert.ok(CustomTemplateBanner.confirmationModal.isVisible, 'Confirmation pop up is shown when we try to change the template');

		await CustomTemplateBanner.confirmationModal.footer.submit.click();

		assert.ok(
			this.setTemplateData.perform.calledWith('3'),
			'setTemplateData callback is called with id 3'
		);
	});

	test('Changing the template should show confirmation popup and click cancel will close the popup', async function (assert) {
		await renderComponentCustomTemplates();

		await CustomTemplateBanner.templateBanner.templatesSelect.trigger.click();

		await CustomTemplateBanner.templateBanner.templatesSelect.list.items.objectAt(2).click();

		assert.ok(CustomTemplateBanner.confirmationModal.isVisible, 'Confirmation pop up is shown when we try to change the template');

		await CustomTemplateBanner.confirmationModal.footer.cancel.click();
		
		assert.notOk(CustomTemplateBanner.confirmationModal.isVisible, 'Confirmation pop up is closed once we click cancel');
	});
});