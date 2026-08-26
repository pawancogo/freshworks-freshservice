import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import eof from 'freshservice/tests/pages/components/module-tickets/description/eof';
import { employeeOffboardingData } from 'freshservice/mirage/constants/module-tickets/eob-eof-description';


module('Integration | Component | app-components | description | eof', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(){
		this.employeeOffboardingData = employeeOffboardingData;
		const rowNum = Math.round(this.employeeOffboardingData.field_data.length / 2);
		this.eofFieldRowStyle = `grid-template-rows: repeat(${rowNum}, 0fr);`;
	});

	test('Show EOF description component with EOF fields', async function(assert) {
		await render(hbs`<AppComponents::Description::Eof
                @eofData = {{this.employeeOffboardingData}}
                @eofFieldRowStyle = {{this.eofFieldRowStyle}}
            />`);
		assert.equal(eof.empEmail, "Andrea <andrea@freshservice.com>", "Email was not rendered as tags");
		assert.equal(eof.empName, "Andrea's <script>alert</script> ~!@#$%^&*()_+{}|:<>?,./;'[]", "Special charecters are unescaped properly for text field");
		assert.equal(eof.multiSelectFieldValue, "First Choice,Second Choice,Third Choice !@#$%^&*()`-=_+[]{}|\\;':\"<>?,./", "Special charecters are unescaped properly for multi select field")
		assert.equal(eof.emptyAttachField, "--", "Empty attachment field is rendered as --");
		assert.equal(eof.urlField, 'https://fsl2warriors.freshservice.com/support/employee_offboarding/new', "Url with html tag sanitized properly for url field");
		assert.ok(eof.withAttachField, 'Attachment is visible');
	});

});
