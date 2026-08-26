import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import eob from 'freshservice/tests/pages/components/module-tickets/description/eob';
import { employeeOnboardingData } from 'freshservice/mirage/constants/module-tickets/eob-eof-description';


module('Integration | Component | app-components | description | eob', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(){
		this.employeeOnboardingData = employeeOnboardingData;
		const rowNum = Math.round(this.employeeOnboardingData.length / 2);
		this.eofFieldRowStyle = `grid-template-rows: repeat(${rowNum}, 0fr);`
		
	});

	test('Show EOB description component with EOB fields', async function(assert) {
		await render(hbs`<AppComponents::Description::Eob
				@eobData = {{this.employeeOnboardingData}}
				@eobFieldRowStyle = {{this.eobFieldRowStyle}}
			/>`);
		assert.equal(eob.rmName, "Andrea <andrea@yopmail.com>", "Email was not rendered as tags");
		assert.equal(eob.empName, "Andrea onb't ~!@#$%^&*()_+{}|:\"<>?,./;'[]\\-=", "Special charecters are unescaped properly for text field");
		assert.equal(eob.multiSelectFieldValue, "First Choice,Second Choice,Third Choice !@#$%^&*()`-=_+[]{}|\\;':\"<>?,./", "Special charecters are unescaped properly for multi select field")
		assert.equal(eob.emptyAttachField, "--", "Empty attachment field is rendered as --");
		assert.equal(eob.urlField, 'https://fsl2warriors.freshservice.com/support/employee_offboarding/new', "Url with html tag sanitized properly for url field");
		assert.ok(eob.withAttachField, 'Attachment is visible');
	});

});
