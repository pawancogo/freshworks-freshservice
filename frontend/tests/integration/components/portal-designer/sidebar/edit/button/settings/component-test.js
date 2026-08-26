import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render, fillIn, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

const EXPECTED_VALUE = 'sample text';
const EXPECTED_TRANSLATION_PATH = 'sample path';

const MOCK_SELECTION_DATA = { 
	styleData: { marginTop: '0px' }, 
	elementProperties: {
		customButtonProperties: { marginTop: '10px', fontSize: '12px' },
		text: 'test',link: "#", translationPath: EXPECTED_TRANSLATION_PATH
	}
};

const MOCK_SELECTION_STYLE = {
	alignment: '',
	background: ''
};

const MOCK_LANGUAGE_MAPPING = {
	id: 'en',
	value: 'English'
};

module('Integration | Component | portal-designer/sidebar/edit/button/settings', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.server.loadFixtures('languages');
		const builder = this.owner.lookup('service:portal-builder');
		this.translationService = this.owner.lookup('service:portal-designer-translations');
		this.translationService.set('primaryLanguage', MOCK_LANGUAGE_MAPPING)
		this.translationService.set('updatePrimaryTranslation', function(){
			// do nothing
		})

		this.translationService.set('initTextTranslations', function(){
			//do nothing
		})
		
		builder.selection.data = MOCK_SELECTION_DATA;
		builder.sendToPortal = function () {
			//do nothing
		}
		builder.updateAttribute = function () {
			//do nothing
		}
		builder.onPropertyChange = function () {
			// do nothing
		}
		this.set('selectionStyle', MOCK_SELECTION_STYLE)
	})

	test('it renders text-buttons', async function (assert) {
		

		await render(hbs`
    	<PortalDesigner::Sidebar::Edit::Button::Settings/>`);
		assert.ok(true);
		assert.dom('.requester-portal-designer-collapsible').exists();
		assert.dom('.button-properties').exists();
		assert.dom('.button-text').exists();
		assert.dom('.button-text').exists();
		assert.dom('.button-link').exists();
	});

	test('it renders text-buttons and triggeres input change', async function (assert) {
		

		this.builder = this.owner.lookup('service:portal-builder');
		const sampleUrl = 'https://www.freshworks.com/';
		this.builder.sendToPortal = function () {
			//do nothing
		}
		this.builder.updateAttribute = function (templateName, id, type, value) {
			//do nothing
			assert.equal(sampleUrl, value, 'sampleUrl should be equal to event triggred value')
		}
		await render(hbs`
    	<PortalDesigner::Sidebar::Edit::Button::Settings/>`);
		assert.dom('.requester-portal-designer-collapsible').exists();
		assert.dom('.button-properties').exists();
		assert.dom('.button-link-input').exists();
		//this will trigger builder.updateAttribute in which assertion is added
		fillIn('.button-link-input', sampleUrl);


	});

	test('it renders text-buttons and trigger click', async function (assert) {
		

		this.translationService = this.owner.lookup('service:portal-designer-translations');

		this.translationService.set('updatePrimaryTranslation', function(translationPath, value){
			assert.equal(translationPath, EXPECTED_TRANSLATION_PATH, 'The translationPath should be equal to expectedTranslationPath');
			assert.equal(value, EXPECTED_VALUE, 'Value and expected value should be same')
		})

		this.translationService.set('initTextTranslations', function(translationPath){
			assert.equal(translationPath, EXPECTED_TRANSLATION_PATH, 'The translationPath should be equal to expectedTranslationPath');
		})

		await render(hbs`
    	<PortalDesigner::Sidebar::Edit::Button::Settings/>`);
		assert.ok(true);
		assert.dom('.requester-portal-designer-collapsible').exists();
		assert.dom('.button-properties').exists();
		assert.dom('.button-text-input').exists();
		assert.dom('.button-link').exists();
		await fillIn('.button-text-input', EXPECTED_VALUE)
		click('.button-link')
	});


	test('it renders text-buttons with translation model', async function (assert) {
		
		this.set('isTranslationsModalOpen', true)

		await render(hbs`
    	<PortalDesigner::Sidebar::Edit::Button::Settings/>`);
		assert.dom('.btn-link').exists();
	});

	test('it renders text-buttons with translation model and triggers click', async function (assert) {
		
		this.set('isTranslationsModalOpen', true)
		this.translationService = this.owner.lookup('service:portal-designer-translations');
		//this will be triggered when '.btn-link' is clicked
		this.translationService.set('updatePrimaryTranslation', function(translationPath, value){
			assert.equal(translationPath, EXPECTED_TRANSLATION_PATH, 'The translationPath should be equal to expectedTranslationPath');
			assert.equal(value, EXPECTED_VALUE, 'Value and expected value should be same')
		})

		this.translationService.set('initTextTranslations', function(translationPath){
			assert.equal(translationPath, EXPECTED_TRANSLATION_PATH, 'The translationPath should be equal to expectedTranslationPath');
		})

		await render(hbs`
    	<PortalDesigner::Sidebar::Edit::Button::Settings/>`);
		assert.dom('.btn-link').exists();
		click('.btn-link');
	});

});
