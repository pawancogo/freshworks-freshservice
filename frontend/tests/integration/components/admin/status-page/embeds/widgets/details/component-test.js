import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { t } from 'ember-intl/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";
import { create } from "ember-cli-page-object";
import faker from 'faker';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import STATUS_WIDGET from 'freshservice/tests/pages/components/admin/status-page/embeds/widgets/details';
import StatusPageCancelPopup from 'freshservice/tests/pages/components/admin/status-page/cancel-confirmation-modal';
import updateConfirmationPopup from 'freshservice/tests/pages/components/admin/status-page/embeds/update-confirmation';
import { setEmbedModel } from 'freshservice/tests/integration/helpers/status-page/embed';
import { setupRouteWillChange } from 'freshservice/tests/lib/stub-router';
import { WIDGET_FORM_SCHEMA, WIDGET_STYLE_FIELDS_SCHEMA, WIDGET_STYLES, WIDGET_POSITIONS, WIDGET_DEFAULT_COLORS } from 'freshservice/constants/admin/status-page/embeds/widgets';

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1
};

const StatusPageCancelPopupPageObject = create(StatusPageCancelPopup);

module('Integration | Component | admin/status-page/embeds/widgets/details', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount(STUB_ACCOUNT);

		this.store = this.owner.lookup('service:store');
		const sinon = getSinonContext();
		const statusPageMR = this.server.create('status-page');
		const model = this.store.createRecord('status-page/widget', {
			style: WIDGET_STYLES.BANNER,
			settings: {
				position: WIDGET_POSITIONS.TOP,
				incident_text_color: WIDGET_DEFAULT_COLORS.TEXT_COLOR,
				incident_bg_color: WIDGET_DEFAULT_COLORS.INCIDENT_BG_COLOR,
				maintenance_text_color: WIDGET_DEFAULT_COLORS.TEXT_COLOR,
				maintenance_bg_color: WIDGET_DEFAULT_COLORS.MAINTENANCE_BG_COLOR,
			}
		});
		const statusPageModel = await this.store.find('status-page', statusPageMR.id);

		//load agents
		const agentsGroups = this.owner.lookup('service:agents-groups');
		await agentsGroups.taskInstance;
		const router = this.owner.lookup('service:router');
		sinon.stub(router, 'transitionTo').callsFake(() => {});
		setProperties(this, {
			router,
			successFlash : spyFlashMessage('success'),
			dangerFlash : spyFlashMessage('danger'),
			model,
			statusPageModel,
			sinon
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});

	const renderComponent = async () => {
		await render(hbs`
			<div id="header-page-title-container"></div>
    	<Admin::StatusPage::Embeds::Widgets::Details
				@model = {{this.model}}
				@statusPageModel = {{this.statusPageModel}}
			/>
    `);
	}

  test('it renders', async function(assert) {
		const styleOptionsConfig = WIDGET_FORM_SCHEMA.fields.find((field) => field.name === 'style').getChoices;

		const bannerPositionOptions = WIDGET_STYLE_FIELDS_SCHEMA.banner.options;

		await renderComponent();

		assert.expect(26 + styleOptionsConfig.length + bannerPositionOptions.length);
		assert.equal(STATUS_WIDGET.form.header.text, t('fs.status_page.status_embeds.widget.new'), 'Status widget header is rendered');
		//widget name
		assert.equal(STATUS_WIDGET.form.name.label.text, `${t('fs.status_page.status_embeds.widget.name.label')} *`, 'Status widget name label is rendered');
		assert.equal(STATUS_WIDGET.form.name.input.placeholder, t('fs.status_page.status_embeds.widget.name.placeholder'), 'Status widget name placeholder is rendered');
		assert.ok(STATUS_WIDGET.form.name.input.required, 'widget name is required field');
		//widget style
		const styleField = STATUS_WIDGET.form.style;
		assert.equal(styleField.label.text, t('fs.status_page.status_embeds.widget.style.label'), 'Status widget style label is rendered');
		assert.equal(styleField.radioFields.length, styleOptionsConfig.length, 'style options are rendered');
		styleField.radioFields.forEach((styleFieldOption, index) => {
			assert.equal(styleFieldOption.label.text, styleOptionsConfig[index].value, 'style option label is rendered');
		});

			//first option is selected by default - BANNER
		assert.ok(styleField.radioFields[0].input.checked, 'style field first option(BANNER) is selected by default');

		// widget position
		const positionField = STATUS_WIDGET.form.position;
		assert.equal(positionField.label.text, t('fs.common.position'), 'Status widget position label is rendered');
		assert.equal(positionField.radioFields.length, bannerPositionOptions.length, 'position options are rendered');
		positionField.radioFields.forEach((positionFieldOption, index) => {
			assert.equal(positionFieldOption.label.text, bannerPositionOptions[index].label, 'position option label is rendered');
		});

			//first option is selected by default - TOP
		assert.ok(positionField.radioFields[0].input.checked, 'position field first option(TOP) is selected by default');

		// incident text Color
		assert.equal(STATUS_WIDGET.form.incidentTextColor.textInput.label.text, `${t('fs.status_page.status_embeds.widget.incident_text_color')} *`, 'incident text color label is rendered');
		assert.equal(STATUS_WIDGET.form.incidentTextColor.textInput.input.value, WIDGET_DEFAULT_COLORS.TEXT_COLOR, 'default color is rendered');
		assert.equal(STATUS_WIDGET.form.incidentTextColor.textInput.input.placeholder, t('fs.common.placeholders.color_code'), 'incident text color placeholder is rendered');
		assert.ok(STATUS_WIDGET.form.incidentTextColor.textInput.input.required, 'text color is required field');

		// incident background Color
		assert.equal(STATUS_WIDGET.form.incidentBgColor.textInput.label.text, `${t('fs.status_page.status_embeds.widget.incident_bg_color')} *`, 'incident bg color label is rendered');
		assert.equal(STATUS_WIDGET.form.incidentBgColor.textInput.input.value, WIDGET_DEFAULT_COLORS.INCIDENT_BG_COLOR, 'default color is rendered');
		assert.equal(STATUS_WIDGET.form.incidentBgColor.textInput.input.placeholder, t('fs.common.placeholders.color_code'), 'incident bg color placeholder is rendered');
		assert.ok(STATUS_WIDGET.form.incidentBgColor.textInput.input.required, 'incident bg color is required field');

		// maintenance text Color
		assert.equal(STATUS_WIDGET.form.maintenanceTextColor.textInput.label.text, `${t('fs.status_page.status_embeds.widget.maintenance_text_color')} *`, 'maintenance text color label is rendered');
		assert.equal(STATUS_WIDGET.form.maintenanceTextColor.textInput.input.value, WIDGET_DEFAULT_COLORS.TEXT_COLOR, 'default color is rendered');
		assert.equal(STATUS_WIDGET.form.maintenanceTextColor.textInput.input.placeholder, t('fs.common.placeholders.color_code'), 'maintenance text color placeholder is rendered');
		assert.ok(STATUS_WIDGET.form.maintenanceTextColor.textInput.input.required, 'text color is required field');

		// incident background Color
		assert.equal(STATUS_WIDGET.form.maintenanceBgColor.textInput.label.text, `${t('fs.status_page.status_embeds.widget.maintenance_bg_color')} *`, 'maintenance bg color label is rendered');
		assert.equal(STATUS_WIDGET.form.maintenanceBgColor.textInput.input.value, WIDGET_DEFAULT_COLORS.MAINTENANCE_BG_COLOR, 'default color is rendered');
		assert.equal(STATUS_WIDGET.form.maintenanceBgColor.textInput.input.placeholder, t('fs.common.placeholders.color_code'), 'maintenance bg color placeholder is rendered');
		assert.ok(STATUS_WIDGET.form.maintenanceBgColor.textInput.input.required, 'maintenance bg color is required field');
  });

	test('it renders POPUP style with default position', async function(assert) {
		const popupPositionOptions = WIDGET_STYLE_FIELDS_SCHEMA.popup.options;

		await renderComponent();

		assert.expect(4 + popupPositionOptions.length);

		const styleField = STATUS_WIDGET.form.style;
		//select POPUP style
		await styleField.radioFields[1].input.click();

			//first option is selected by default - BANNER
		assert.ok(styleField.radioFields[1].input.checked, 'stylePOPUP option is selected by default');

		// widget position
		const positionField = STATUS_WIDGET.form.position;
		assert.equal(positionField.label.text, t('fs.common.position'), 'Status widget position label is rendered');
		assert.equal(positionField.radioFields.length, popupPositionOptions.length, 'position options are rendered');
		positionField.radioFields.forEach((positionFieldOption, index) => {
			assert.equal(positionFieldOption.label.text, popupPositionOptions[index].label, 'position option label is rendered');
		});

			//first option is selected by default - TOP_RIGHT
		assert.ok(positionField.radioFields[0].input.checked, 'position field first option(TOP_RIGHT) is selected by default');
  });

	test('it creates banner style widget', async function(assert) {

		await renderComponent();

		await STATUS_WIDGET.form.name.input.fillIn('new widget');
		const positionField = STATUS_WIDGET.form.position;
		await positionField.radioFields[1].input.click();

		await STATUS_WIDGET.form.incidentTextColor.textInput.input.fillIn('#112233');
		await STATUS_WIDGET.form.incidentBgColor.textInput.input.fillIn('#ffffff');
		await STATUS_WIDGET.form.maintenanceTextColor.colorInput.fillIn('#112233');
		await STATUS_WIDGET.form.maintenanceBgColor.colorInput.fillIn('#ffffff');

		await STATUS_WIDGET.footer.saveBtn.click();
		assert.ok(this.successFlash.calledOnceWithExactly(t('fs.status_page.status_embeds.widget.create_success_message', { name: this.model.name })), 'Widget created successfully');
		assert.ok(this.router.transitionTo.calledWithMatch('admin.status-pages.show.embeds.widgets.show', this.model.id), 'Redirected to status widget edit form page');
	});

	test('it shows updateConfirmation modal and updates widget', async function(assert) {
		await setEmbedModel.call(this, 'status-page/widget', {
			store: { adapterOptions: {
				statusPageId: this.statusPageModel.id
			}},
			attrs: {
				style: WIDGET_STYLES.BANNER
			},
			traits: ['withSettings']
		});

		await renderComponent();

		await STATUS_WIDGET.form.name.input.fillIn('update widget');
		const positionField = STATUS_WIDGET.form.position;
		await positionField.radioFields[1].input.click();

		await STATUS_WIDGET.form.incidentTextColor.textInput.input.fillIn('#112233');
		await STATUS_WIDGET.form.incidentBgColor.textInput.input.fillIn('#ffffff');
		await STATUS_WIDGET.form.maintenanceTextColor.colorInput.fillIn('#112233');
		await STATUS_WIDGET.form.maintenanceBgColor.colorInput.fillIn('#ffffff');

		await STATUS_WIDGET.footer.saveBtn.click();
		assert.equal(updateConfirmationPopup.header.text, t('fs.status_page.status_embeds.update_confirmation.header', {name: this.model.name}), 'updateConfirmation modal header is rendered');
		assert.equal(updateConfirmationPopup.description.text, t('fs.status_page.status_embeds.update_confirmation.desc', {type: 'widget'}), 'updateConfirmation modal description is rendered');
		assert.equal(updateConfirmationPopup.saveBtn.text, t('fs.common.save'), 'updateConfirmation modal save button is rendered');
		assert.equal(updateConfirmationPopup.cancelBtn.text, t('fs.common.cancel'), 'updateConfirmation modal cancel button is rendered');

		// closes modal
		await updateConfirmationPopup.cancelBtn.click();
		assert.notOk(updateConfirmationPopup.isVisible, 'updateConfirmation modal is closed');

		//saves widget
		await STATUS_WIDGET.footer.saveBtn.click();
		assert.ok(updateConfirmationPopup.isVisible, 'updateConfirmation modal is opened');
		await updateConfirmationPopup.saveBtn.click();

		assert.ok(this.successFlash.calledOnceWithExactly(t('fs.status_page.status_embeds.widget.edit_success_message', { name: this.model.name })), 'Widget updated successfully');
	});

	test('it shows client side validation errors', async function(assert) {
		await renderComponent();

		await STATUS_WIDGET.form.name.input.fillIn('');
		await STATUS_WIDGET.form.incidentTextColor.textInput.input.fillIn('');
		await STATUS_WIDGET.form.incidentBgColor.textInput.input.fillIn('');
		await STATUS_WIDGET.form.maintenanceTextColor.textInput.input.fillIn('');
		await STATUS_WIDGET.form.maintenanceBgColor.textInput.input.fillIn('');

		await STATUS_WIDGET.footer.saveBtn.click();

		assert.equal(STATUS_WIDGET.form.name.error.text, "This field can't be blank", 'name required validation error is shown');
		assert.equal(STATUS_WIDGET.form.incidentTextColor.textInput.error.text, 'This field is invalid', 'incidentTextColor validation error is shown');
		assert.equal(STATUS_WIDGET.form.incidentBgColor.textInput.error.text, 'This field is invalid', 'incidentBgColor validation error is shown');
		assert.equal(STATUS_WIDGET.form.maintenanceTextColor.textInput.error.text, 'This field is invalid', 'maintenanceTextColor validation error is shown');
		assert.equal(STATUS_WIDGET.form.maintenanceBgColor.textInput.error.text, 'This field is invalid', 'maintenanceBgColor validation error is shown');

		await STATUS_WIDGET.form.name.input.fillIn(faker.lorem.sentence(51));
		assert.equal(STATUS_WIDGET.form.name.error.text, 'This field is too long (maximum is 50 characters)', 'name length validation error is shown');
	});

	test('it shows name already taken error', async function(assert) {
		this.server.nameTakenError = true;

		await renderComponent();

		await STATUS_WIDGET.form.name.input.fillIn('new widget');

		await STATUS_WIDGET.footer.saveBtn.click();
		assert.ok(this.dangerFlash.calledOnceWithExactly(t('fs.status_page.status_embeds.widget.errors.name.taken')), 'Widget name taken error shown');
	});

	test('it shows limit exceeded error', async function(assert) {
		this.server.limitExceedError = true;

		await renderComponent();

		await STATUS_WIDGET.form.name.input.fillIn('new widget');

		await STATUS_WIDGET.footer.saveBtn.click();
		assert.ok(this.dangerFlash.calledOnceWithExactly(t('fs.status_page.status_embeds.widget.errors.base.embed_limit_exceeded')), 'Widget limit exceeded error shown');
	});

	test('it shows internal server error', async function(assert) {
		this.server.internalServerError = true;

		await renderComponent();

		await STATUS_WIDGET.form.name.input.fillIn('new widget');

		await STATUS_WIDGET.footer.saveBtn.click();
		assert.ok(this.dangerFlash.calledOnceWithExactly(t('fs.errors.something_went_wrong')), 'Something went wrong error is shown for other BE error response');
	});

	test('it discards changes and routes to list page in NEW form', async function(assert) {
		await renderComponent();

		await STATUS_WIDGET.form.name.input.fillIn('new widget');
		setupRouteWillChange(this.router, 'admin.status-pages.show.embeds.widgets.new');
		await STATUS_WIDGET.footer.cancelBtn.click();

		assert.equal(StatusPageCancelPopupPageObject.title.text, t('fs.status_page.discard_changes'), 'cancel pop-up title is rendered');
		assert.equal(StatusPageCancelPopupPageObject.description.text, t('fs.status_page.discard_description'), 'cancel pop-up description is rendered');
		assert.equal(StatusPageCancelPopupPageObject.footer.discard.text, t('fs.status_page.discard'), 'cancel pop-up discard button is rendered');
		assert.equal(StatusPageCancelPopupPageObject.footer.cancel.text, t('fs.common.cancel'), 'cancel pop-up cancel button is rendered');

		await StatusPageCancelPopupPageObject.footer.discard.click();
		assert.ok(this.model.isDeleted, 'Deleted created badge model');
		assert.ok(this.router.transitionTo.calledWithMatch(STATUS_PAGES_ROUTES.WIDGETS), 'Redirected to widgets list page');
	});

	test('it discards changes and routes to list page in Edit form', async function(assert) {
		await setEmbedModel.call(this, 'status-page/widget', {
			store: { adapterOptions: {
				statusPageId: this.statusPageModel.id
			}},
			traits: ['withSettings']
		});
		const prevName = this.model.name;
		const updatedName = 'edit widget';
		await renderComponent();
		await STATUS_WIDGET.form.name.input.fillIn(updatedName);
		assert.equal(this.model.name, updatedName, 'Widget name changed');
		setupRouteWillChange(this.router, 'admin.status-pages.show.embeds.widgets.show');
		await STATUS_WIDGET.footer.cancelBtn.click();

		await StatusPageCancelPopupPageObject.footer.discard.click();
		assert.equal(this.model.name, prevName, 'Rollback model changes is successful');
		assert.ok(this.router.transitionTo.calledWithMatch(STATUS_PAGES_ROUTES.WIDGETS), 'Redirected to widgets list page');
	});

	test('it should not discard changes on click of cancel popup', async function(assert) {
		await renderComponent();
		const widgetName = 'new widget';

		await STATUS_WIDGET.form.name.input.fillIn(widgetName);
		setupRouteWillChange(this.router, 'admin.status-pages.show.embeds.widgets.new');
		await STATUS_WIDGET.footer.cancelBtn.click();
		this.router.transitionTo.resetHistory();

		assert.ok(StatusPageCancelPopupPageObject.isVisible, 'cancel pop-up is opened');

		await StatusPageCancelPopupPageObject.footer.cancel.click();
		assert.equal(STATUS_WIDGET.form.name.input.value, widgetName, 'Changes are not rollback');
		assert.ok(this.router.transitionTo.notCalled, 'discard changes is rejected');
	});
});
