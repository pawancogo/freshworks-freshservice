import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import JourneyData from 'freshservice/tests/pages/components/app-components/journey-data';
import JOURNEY_DATA from 'freshservice/mirage/fixtures/journey-data';

module('Integration | Component | app-components/journey-data', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.journeyData = JOURNEY_DATA;
	});

	test('it renders attachment and paragraph fields spanned across two columns', async function (assert) {
		await render(hbs`
			<AppComponents::JourneyData @journeyData={{this.journeyData}} />
    `);

		assert.ok(JourneyData.isParagraphFieldVisible, 'Paragraph field is visible');
		assert.ok(JourneyData.isParagraphTwoColumnField, 'Paragraph field has full-width-field class');

		assert.ok(JourneyData.isAttachmentFieldVisible, 'Attachment field is visible');
		assert.ok(JourneyData.isAttachmentTwoColumnField, 'Attachment field has full-width-field class');
	});


	test('It renders basic field values', async function (assert) {
		await render(hbs`
			<AppComponents::JourneyData @journeyData={{this.journeyData}} />
    `);

		assert.equal(JourneyData.emailFieldValue, "support123@team.com", "Email was rendered as expected");

		assert.equal(JourneyData.textFieldValue, "Andrea onb't ~!@#$%^&*()_+{}|:\"<>?,./;'[]\\-=", "Special charecters are unescaped for text field");

		assert.equal(JourneyData.multiSelectFieldValue, "First Choice, Second Choice, Third Choice !@#$%^&*()`-=_+[]{}|\\;':\"<>?,./", "Special charecters are unescaped properly for multi select field");

		assert.equal(JourneyData.urlFieldValue, 'https://fsl2warriors.freshservice.com/support/employee_offboarding/new', "Url with html tag is sanitized for url field");

		assert.equal(JourneyData.emptyTextFieldValue, "--", "Empty field value is rendered as expected");
	});

	test('It renders attachment field with files', async function (assert) {
		await render(hbs`
			<AppComponents::JourneyData @journeyData={{this.journeyData}} />
    `);

		assert.equal(JourneyData.attachedFiles.length, 2, "2 attached files are present");

		assert.equal(JourneyData.attachedFiles.objectAt(0).fileName, "PreviousEmploymentDetails.png", "File name is present");

		assert.ok(JourneyData.attachedFiles.objectAt(0).isDownloadBtnVisible, "File download button is present");

		assert.equal(JourneyData.emptyAttachmentFieldValue, "--", "Empty attachment field is rendered as --");
	});

});
