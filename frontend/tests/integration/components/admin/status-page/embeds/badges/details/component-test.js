import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { setProperties, set } from '@ember/object';
import { t } from 'ember-intl/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";
import { create } from "ember-cli-page-object";
import faker from 'faker';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { createFile } from 'freshservice/tests/lib/utils';
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import StatusBadge from 'freshservice/tests/pages/components/admin/status-page/embeds/badges/details';
import StatusPageCancelPopup from 'freshservice/tests/pages/components/admin/status-page/cancel-confirmation-modal';
import updateConfirmationPopup from 'freshservice/tests/pages/components/admin/status-page/embeds/update-confirmation';
import { BADGE_STYLE_FIELDS_SCHEMA, BADGE_FORM_SCHEMA, BADGE_SETTINGS_DEFAULT_VALUES, BADGE_STYLES } from 'freshservice/constants/admin/status-page/embeds/badge';
import { setupRouteWillChange } from 'freshservice/tests/lib/stub-router';
import { setEmbedModel } from 'freshservice/tests/integration/helpers/status-page/embed';
import { getCssVariable } from 'freshservice/tests/helpers/dom-helper';

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1
};

const StatusPageCancelPopupPageObject = create(StatusPageCancelPopup);

module('Integration | Component | admin/status-page/embeds/badges/details', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount(STUB_ACCOUNT);

		this.store = this.owner.lookup('service:store');
		const sinon = getSinonContext();
		const statusPageMR = this.server.create('status-page');
		const model = this.store.createRecord('status-page/badge', {
			style: BADGE_STYLES.COMPACT,
			settings: {
				text_color: BADGE_SETTINGS_DEFAULT_VALUES[BADGE_STYLES.COMPACT].text_color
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
    	<Admin::StatusPage::Embeds::Badges::Details
				@model={{this.model}}
				@statusPageModel = {{this.statusPageModel}}
			/>
    `);
	}

  test('it renders', async function(assert) {
		const styleFieldSchema = BADGE_FORM_SCHEMA.fields.find((field) => field.name === 'style');
		const styleOptionsConfig = styleFieldSchema.getChoices;

		await renderComponent();

		assert.expect(14 + styleOptionsConfig.length);
		assert.equal(StatusBadge.form.header.text, t('fs.status_page.status_embeds.badge.new'), 'Status badge header is rendered');
		//badge name
		assert.equal(StatusBadge.form.name.label.text, `${t('fs.status_page.status_embeds.badge.name.label')} *`, 'Status badge name label is rendered');
		assert.equal(StatusBadge.form.name.input.placeholder, t('fs.status_page.status_embeds.badge.name.placeholder'), 'Status badge name placeholder is rendered');
		assert.ok(StatusBadge.form.name.input.required, 'badge name is required field');
		//badge style
		const styleField = StatusBadge.form.style;
		assert.equal(styleField.label.text, t('fs.status_page.status_embeds.badge.style.label'), 'Status badge style label is rendered');
		assert.equal(styleField.radioFields.length, styleOptionsConfig.length, 'style options are rendered');
		styleField.radioFields.forEach((styleFieldOption, index) => {
			assert.equal(styleFieldOption.label.text, styleOptionsConfig[index].value, 'style option label is rendered');
		});
			//first option is selected by default - COMPACT
		assert.ok(styleField.radioFields[0].input.checked, 'style field first option(COMPACT) is selected by default');

		//COMPACT fields - only text Color
		assert.equal(StatusBadge.form.textColor.textInput.label.text, `${t('fs.status_page.status_embeds.badge.text_color')} *`, 'text color label is rendered');
		assert.equal(StatusBadge.form.textColor.textInput.input.value, BADGE_SETTINGS_DEFAULT_VALUES[BADGE_STYLES.COMPACT].text_color, 'default color is rendered');
		assert.equal(StatusBadge.form.textColor.textInput.input.placeholder, t('fs.common.placeholders.color_code'), 'text color placeholder is rendered');
		assert.ok(StatusBadge.form.textColor.textInput.input.required, 'text color is required field');

		//COMPACT preview
		assert.true(
			StatusBadge.preview.info_banner.isVisible,
			'alert banner is visible'
		);
		assert.true(
			StatusBadge.preview.preview_container.badge_type.compact.svg.isVisible,
			'compact type svg is visible'
		);
		assert.true(
			StatusBadge.preview.preview_container.badge_type.compact.text.isVisible,
			'compact type text is visible'
		);
  });

  test('it renders default highlighted fields', async function(assert) {
		await renderComponent();

		const styleField = StatusBadge.form.style;
		//select HIGHLIGHTED option
		await styleField.radioFields[1].input.click();
		assert.ok(styleField.radioFields[1].input.checked, 'style field second option(highlighted) is selected');

		//HIGHLIGHTED fields
		// status label field
		assert.equal(StatusBadge.form.statusLabel.label.text, t('fs.status_page.status_embeds.badge.status_label.label'), 'StatusLabel label is rendered');
		assert.equal(StatusBadge.form.statusLabel.input.placeholder, t('fs.status_page.status_embeds.badge.status_label.placeholder'), 'StatusLabel placeholder is rendered');
		assert.equal(StatusBadge.form.statusLabel.input.value, t('fs.status_page.status_embeds.badge.system_status'), 'StatusLabel default value is rendered');

		assert.equal(
			StatusBadge.preview.preview_container.badge_type.highlighted.label.text,
			t('fs.status_page.status_embeds.badge.system_status'),
			'Status label is rendered'
		);
		assert.equal(
			StatusBadge.preview.preview_container.badge_type.highlighted.value.text,
			t(
				'fs.status_page.customization.advanced.display.operational_message_placeholder', {
					locale : 'en'
				}
			),
			'Status value is rendered'
		);
		assert.true(
			StatusBadge.preview.preview_container.badge_type.timestamp.isVisible,
			'Timestamp is visible'
		);

		await StatusBadge.form.statusLabel.input.fillIn('Status Update');
		assert.equal(
			StatusBadge.preview.preview_container.badge_type.highlighted.label.text,
			'Status Update',
			'Status label is updated'
		);

		// backgroundColor field
		assert.equal(StatusBadge.form.backgroundColor.textInput.label.text, `${t('fs.status_page.status_embeds.badge.background_color')} *`, 'backgroundColor label is rendered');
		assert.equal(StatusBadge.form.backgroundColor.textInput.input.value, BADGE_SETTINGS_DEFAULT_VALUES[BADGE_STYLES.HIGHLIGHTED].text_bg_color, 'default backgroundColor is rendered');
		assert.equal(StatusBadge.form.backgroundColor.textInput.input.placeholder, t('fs.common.placeholders.color_code'), 'backgroundColor placeholder is rendered');
		assert.ok(StatusBadge.form.backgroundColor.textInput.input.required, 'backgroundColor is required field');

		await StatusBadge.form.backgroundColor.textInput.input.fillIn('#eb3440');
			assert.equal(
				getCssVariable(
					StatusBadge.preview.preview_container.style,
					'--freshstatus-embeds-text-bg-color'
				),
				'#eb3440',
				'Body background color #eb3440 is applied for the label'
			);

		// textColor field
		assert.equal(StatusBadge.form.textColor.textInput.label.text, `${t('fs.status_page.status_embeds.badge.text_color')} *`, 'text color label is rendered');
		assert.equal(StatusBadge.form.textColor.textInput.input.value, BADGE_SETTINGS_DEFAULT_VALUES[BADGE_STYLES.HIGHLIGHTED].text_color, 'default color is rendered');
		assert.equal(StatusBadge.form.textColor.textInput.input.placeholder, t('fs.common.placeholders.color_code'), 'text color placeholder is rendered');
		assert.ok(StatusBadge.form.textColor.textInput.input.required, 'text color is required field');

		await StatusBadge.form.textColor.textInput.input.fillIn('#323232');
			assert.equal(
				getCssVariable(
					StatusBadge.preview.preview_container.style,
					'--freshstatus-embeds-text-color'
				),
				'#323232',
				'Text color #323232 is applied for the label'
			);

		//roundedCorners field
		assert.equal(StatusBadge.form.roundedCorners.label.text, t('fs.status_page.status_embeds.badge.rounded_corners'), 'rounded corners label is rendered');
		assert.ok(StatusBadge.form.roundedCorners.checkbox.checked, 'roundedCorners is checked by default');

		await StatusBadge.form.roundedCorners.checkbox.click();
			assert.equal(
				getCssVariable(
					StatusBadge.preview.preview_container.style,
					'--freshstatus-embeds-rounded'
				),
				'0',
				'Borders rounded is removed'
			);

		//displayTimestamp field
		assert.equal(StatusBadge.form.displayTimestamp.label.text, t('fs.status_page.status_embeds.badge.display_timestamp'), 'display timestamp label is rendered');
		assert.ok(StatusBadge.form.displayTimestamp.checkbox.checked, 'displayTimestamp is checked by default');

		// timestampColor field
		assert.equal(StatusBadge.form.timestampColor.textInput.label.text, `${t('fs.status_page.status_embeds.badge.timestamp_color')} *`, 'timestampColor label is rendered');
		assert.equal(StatusBadge.form.timestampColor.textInput.input.value, BADGE_SETTINGS_DEFAULT_VALUES[BADGE_STYLES.HIGHLIGHTED].timestamp_color, 'default timestampColor is rendered');
		assert.equal(StatusBadge.form.timestampColor.textInput.input.placeholder, t('fs.common.placeholders.color_code'), 'timestampColor placeholder is rendered');
		assert.ok(StatusBadge.form.timestampColor.textInput.input.required, 'timestampColor is required field');

		await StatusBadge.form.timestampColor.textInput.input.fillIn('#323232');
			assert.equal(
				getCssVariable(
					StatusBadge.preview.preview_container.style,
					'--freshstatus-embeds-timestamp-color'
				),
				'#323232',
				'Timestamp color #323232 is applied'
			);

  });

	test('it renders default tile fields', async function(assert) {
		const tileStyleOptions = BADGE_STYLE_FIELDS_SCHEMA.tileStyle.options;

		await renderComponent();

		assert.expect(14 + tileStyleOptions.length);
		const styleField = StatusBadge.form.style;
		//select TILE option
		await styleField.radioFields[2].input.click();
		assert.ok(styleField.radioFields[2].input.checked, 'style field - third option(tile) is selected');

		//TILE fields
		//tileFormat
		const tileFormat = StatusBadge.form.tileFormat;
		assert.equal(tileFormat.label.text, t('fs.status_page.status_embeds.badge.tile_style.label'), 'Tile format label is rendered');
		assert.equal(tileFormat.radioFields.length, tileStyleOptions.length, 'Tile format options are rendered');
		tileFormat.radioFields.forEach((tileFormatOption, index) => {
			assert.equal(tileFormatOption.label.text, tileStyleOptions[index].value, 'Tile format option label is rendered');
		});

		//first option is selected by default - LOGO_WITH_TEXT
		assert.ok(tileFormat.radioFields[0].input.checked, 'tileFormat field first option(LOGO_WITH_TEXT) is selected by default');

		//display text is visible when LOGO_WITH_TEXT is selected
		assert.equal(StatusBadge.form.displayText.label.text, t('fs.status_page.status_embeds.badge.display_text.label'), 'displayText label is rendered');
		assert.equal(StatusBadge.form.displayText.input.placeholder, t('fs.status_page.status_embeds.badge.display_text.placeholder'), 'displayText placeholder is rendered');

		//TODO:RAJ:preview input statusLabel

		// select ONLY_LOGO option
		await tileFormat.radioFields[1].input.click();

		//logo
		assert.equal(StatusBadge.form.logo.label.text, t('fs.status_page.status_embeds.badge.upload_logo'), 'logo label is rendered');
		assert.equal(StatusBadge.form.logo.fileSection.hint.text, t('fs.common.upload_recommended_size', {
			size: 60,
		}), 'logo hint is rendered');
		//when status page does not have logo
		assert.notOk(StatusBadge.form.logo.image.isVisible,'status page logo field renders without image');
		//add image
		const imageName = 'sample1.png';
		let file = createFile(imageName, 2*1024, 'image/png');
		await StatusBadge.form.addLogo(file);
		await settled();
		assert.equal(this.model.get('logo.contentFileName'), imageName, 'logo image is added');

		//remove image
		await StatusBadge.form.logo.removeFile.click();
		assert.equal(this.model.get('logo.content'), null, 'status badge logo is removed');

		//display text is not visible when ONLY_LOGO is selected
		assert.notOk(StatusBadge.form.displayText.isVisible, 'display text is not present when ONLY_LOGO option is selected');

		//displayTimestamp field
		assert.equal(StatusBadge.form.displayTimestamp.label.text, t('fs.status_page.status_embeds.badge.display_timestamp'), 'display timestamp label is rendered');
		assert.ok(StatusBadge.form.displayTimestamp.checkbox.checked, 'displayTimestamp is checked by default');

		//TODO:RAJ:preview assertions when not selected
  });

	test('it renders default logo in create form', async function(assert) {
		const logo = this.server.create('status-attachment');
		const statusPageMR = this.server.create('status-page', { logo });
		const statusPage = await this.store.find('status-page', statusPageMR.id);
		set(this, 'statusPageModel', statusPage);

		await renderComponent();

		const styleField = StatusBadge.form.style;
		//select TILE option
		await styleField.radioFields[2].input.click();
		assert.equal(StatusBadge.form.logo.image.url, this.statusPageModel.get('logo.canonicalUrl'),'status page logo is rendered by default');
	});

	test('it shows error when logo is not uploaded', async function(assert) {
		this.server.networkError = true;
		let corruptFile = createFile("sample.png", 2*1024, 'image/png'); // Generating file
		await renderComponent();
		const styleField = StatusBadge.form.style;
		//select TILE option
		await styleField.radioFields[2].input.click();

		await StatusBadge.form.addLogo(corruptFile);
		await settled();
		assert.equal(StatusBadge.form.logo.error.text, t('fs.validation.upload_error'), 'network error is shown');
	});

	test('it shows client side validation error for logo when invalid image is uploaded', async function(assert) {
		let invalidImage = createFile("sample.svg", 2*1024, 'image/svg'); // Generating file
		await renderComponent();
		const styleField = StatusBadge.form.style;
		//select TILE option
		await styleField.radioFields[2].input.click();

		await StatusBadge.form.addLogo(invalidImage);
		await settled();
		assert.equal(StatusBadge.form.logo.error.text, t('fs.validation.invalid_image_format'), 'invalid validation error is shown');
	});

	test('Edit form: it renders compact fields', async function(assert) {
		await setEmbedModel.call(this, 'status-page/badge', {
			store: { adapterOptions: {
				statusPageId: this.statusPageModel.id
			}},
			attrs: {
				style: BADGE_STYLES.COMPACT
			},
			traits: ['withCompactSettings']
		});

		await renderComponent();
		assert.equal(StatusBadge.form.header.text, t('fs.status_page.status_embeds.badge.edit'), 'Status badge edit header is rendered');
		assert.equal(StatusBadge.form.name.input.value, this.model.name, 'Status badge name is rendered');
		const styleField = StatusBadge.form.style;
		assert.ok(styleField.radioFields[0].input.checked, 'style field first option(COMPACT) is selected');
		assert.equal(StatusBadge.form.textColor.textInput.input.value, this.model.settings.text_color, 'text color is rendered');
	});

	test('it should rollback badge attributes when style options are changes', async function(assert) {
		await setEmbedModel.call(this, 'status-page/badge', {
			store: { adapterOptions: {
				statusPageId: this.statusPageModel.id
			}},
			attrs: {
				style: BADGE_STYLES.TILE,
				logo: this.server.create('status-attachment')
			},
			traits: ['withTileSettings']
		});

		const savedLogoId = this.model.get('logo.id');

		await renderComponent();
		// make some changes
		await StatusBadge.form.logo.removeFile.click();
		assert.equal(this.model.get('logo.content'), null, 'logo is removed');

		const styleField = StatusBadge.form.style;
		//select COMPACT option
		await styleField.radioFields[0].input.click();
		// again select TILE(previous) option
		await styleField.radioFields[2].input.click();
		// should retain saved changes
		assert.equal(this.model.get('logo.id'), savedLogoId, 'rollback logo changes is successful');
	});



	test('it creates compact style badge', async function(assert) {

		await renderComponent();

		await StatusBadge.form.name.input.fillIn('new badge');

		await StatusBadge.footer.saveBtn.click();
		assert.ok(this.successFlash.calledOnceWithExactly(t('fs.status_page.status_embeds.badge.create_success_message', { name: this.model.name })), 'Badge created successfully');
		assert.ok(this.router.transitionTo.calledWithMatch('admin.status-pages.show.embeds.badges.show', this.model.id), 'Redirected to status badge edit form page');
	});

	test('it updates style badge', async function(assert) {
		await setEmbedModel.call(this, 'status-page/badge', {
			store: { adapterOptions: {
				statusPageId: this.statusPageModel.id
			}},
			attrs: {
				style: BADGE_STYLES.HIGHLIGHTED
			},
			traits: ['withHighlightedSettings']
		});
		await renderComponent();

		const styleField = StatusBadge.form.style;
		//select COMPACT option
		await styleField.radioFields[0].input.click();

		await StatusBadge.form.name.input.fillIn('update badge');
		await StatusBadge.form.textColor.textInput.input.fillIn('#ffffff');

		await StatusBadge.footer.saveBtn.click();

		assert.equal(updateConfirmationPopup.header.text, t('fs.status_page.status_embeds.update_confirmation.header', {name: this.model.name}), 'updateConfirmation modal header is rendered');
		assert.equal(updateConfirmationPopup.description.text, t('fs.status_page.status_embeds.update_confirmation.desc', {type: 'badge'}), 'updateConfirmation modal description is rendered');
		assert.equal(updateConfirmationPopup.saveBtn.text, t('fs.common.save'), 'updateConfirmation modal save button is rendered');
		assert.equal(updateConfirmationPopup.cancelBtn.text, t('fs.common.cancel'), 'updateConfirmation modal cancel button is rendered');

		// closes modal
		await updateConfirmationPopup.cancelBtn.click();
		assert.notOk(updateConfirmationPopup.isVisible, 'updateConfirmation modal is closed');

		//saves badge
		await StatusBadge.footer.saveBtn.click();
		assert.ok(updateConfirmationPopup.isVisible, 'updateConfirmation modal is opened');
		await updateConfirmationPopup.saveBtn.click();

		assert.ok(this.successFlash.calledOnceWithExactly(t('fs.status_page.status_embeds.badge.edit_success_message', { name: this.model.name })), 'Badge updated successfully');
	});

	test('it shows validation error', async function(assert) {
		await renderComponent();

		await StatusBadge.form.textColor.textInput.input.fillIn('');

		await StatusBadge.footer.saveBtn.click();

		assert.equal(StatusBadge.form.name.error.text, "This field can't be blank", 'name validation error is shown');
		assert.equal(StatusBadge.form.textColor.textInput.error.text, 'This field is invalid', 'textColor validation error is shown');

		await StatusBadge.form.name.input.fillIn(faker.lorem.sentence(51));
		assert.equal(StatusBadge.form.name.error.text, 'This field is too long (maximum is 50 characters)', 'name length validation error is shown');
	});

	test('it shows name already taken error', async function(assert) {
		this.server.nameTakenError = true;

		await renderComponent();

		await StatusBadge.form.name.input.fillIn('new badge');

		await StatusBadge.footer.saveBtn.click();
		assert.ok(this.dangerFlash.calledOnceWithExactly(t('fs.status_page.status_embeds.badge.errors.name.taken')), 'Badge name taken error shown');
	});

	test('it shows limit exceeded error', async function(assert) {
		this.server.limitExceedError = true;

		await renderComponent();

		await StatusBadge.form.name.input.fillIn('new badge');

		await StatusBadge.footer.saveBtn.click();
		assert.ok(this.dangerFlash.calledOnceWithExactly(t('fs.status_page.status_embeds.badge.errors.base.embed_limit_exceeded')), 'Badge limit exceeded error shown');
	});

	test('it shows internal server error', async function(assert) {
		this.server.internalServerError = true;

		await renderComponent();

		await StatusBadge.form.name.input.fillIn('new badge');

		await StatusBadge.footer.saveBtn.click();
		assert.ok(this.dangerFlash.calledOnceWithExactly(t('fs.errors.something_went_wrong')), 'Something went wrong error is shown');
	});

	test('it discards changes and routes to list page - NEW form', async function(assert) {
		await renderComponent();

		await StatusBadge.form.name.input.fillIn('new badge');
		setupRouteWillChange(this.router, 'admin.status-pages.show.embeds.badges.new');
		await StatusBadge.footer.cancelBtn.click();

		assert.equal(StatusPageCancelPopupPageObject.title.text, t('fs.status_page.discard_changes'), 'cancel pop-up title is rendered');
		assert.equal(StatusPageCancelPopupPageObject.description.text, t('fs.status_page.discard_description'), 'cancel pop-up description is rendered');
		assert.equal(StatusPageCancelPopupPageObject.footer.discard.text, t('fs.status_page.discard'), 'cancel pop-up discard button is rendered');
		assert.equal(StatusPageCancelPopupPageObject.footer.cancel.text, t('fs.common.cancel'), 'cancel pop-up cancel button is rendered');

		await StatusPageCancelPopupPageObject.footer.discard.click();
		assert.ok(this.model.isDeleted, 'Deleted created badge model');
		assert.ok(this.router.transitionTo.calledWithMatch(STATUS_PAGES_ROUTES.BADGES), 'Redirected to badges list page');
	});

	test('it discards changes and routes to list page - Edit form', async function(assert) {
		await setEmbedModel.call(this, 'status-page/badge', {
			store: { adapterOptions: {
				statusPageId: this.statusPageModel.id
			}},
			attrs: {
				style: BADGE_STYLES.COMPACT
			},
			traits: ['withCompactSettings']
		});
		const prevName = this.model.name;
		const updatedName = 'edit badge';
		await renderComponent();
		await StatusBadge.form.name.input.fillIn(updatedName);
		assert.equal(this.model.name, updatedName, 'Badge name changed');
		setupRouteWillChange(this.router, 'admin.status-pages.show.embeds.badges.show');
		await StatusBadge.footer.cancelBtn.click();

		await StatusPageCancelPopupPageObject.footer.discard.click();
		assert.equal(this.model.name, prevName, 'Rollback model changes is successful');
		assert.ok(this.router.transitionTo.calledWithMatch(STATUS_PAGES_ROUTES.BADGES), 'Redirected to badges list page');
	});

	test('it should not discard changes on click of cancel popup', async function(assert) {
		await renderComponent();
		const badgeName = 'new badge';

		await StatusBadge.form.name.input.fillIn(badgeName);
		setupRouteWillChange(this.router, 'admin.status-pages.show.embeds.badges.new');
		await StatusBadge.footer.cancelBtn.click();
		this.router.transitionTo.resetHistory();

		assert.equal(StatusPageCancelPopupPageObject.title.text, t('fs.status_page.discard_changes'), 'cancel pop-up title is rendered');
		assert.equal(StatusPageCancelPopupPageObject.description.text, t('fs.status_page.discard_description'), 'cancel pop-up description is rendered');
		assert.equal(StatusPageCancelPopupPageObject.footer.discard.text, t('fs.status_page.discard'), 'cancel pop-up discard button is rendered');
		assert.equal(StatusPageCancelPopupPageObject.footer.cancel.text, t('fs.common.cancel'), 'cancel pop-up cancel button is rendered');

		await StatusPageCancelPopupPageObject.footer.cancel.click();
		assert.equal(StatusBadge.form.name.input.value, badgeName, 'Changes are not rollback');
		assert.ok(this.router.transitionTo.notCalled, 'discard changes is rejected');
	});
});
