import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import formFieldCopy from 'freshservice/tests/pages/components/ui-components/form-field-copy';
module('Integration | Component | ui-components/form-field-copy', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	test('should render form-field-copy component with copy button text', async function (assert) {
		await render(hbs`<UiComponents::FormFieldCopy
					@contentHeading="Heading"
					@content="Content"
					@showBtnText ={{true}} />`);
		assert.ok(formFieldCopy.isPresent, 'form-field-copy component is rendered');
		assert.equal(formFieldCopy.contentContainer.content.text, 'Content', 'content is rendered as expected');
		assert.equal(formFieldCopy.label.text, 'Heading', 'label is rendered as expected');
		assert.equal(formFieldCopy.contentContainer.copyButton.text, t('fs.common.copy'), 'copy button text is rendered as expected');
	});

	test('should render form-field-copy component without copy button text', async function (assert) {
		await render(hbs`<UiComponents::FormFieldCopy
					@contentHeading="Heading"
					@content="Content" />`);
		assert.ok(formFieldCopy.isPresent, 'form-field-copy component is rendered');
		assert.equal(formFieldCopy.contentContainer.copyButton.text, '', 'copy button text is rendered as expected');
	});

	test('should render form-field-copy component in multiple lines', async function (assert) {
		await render(hbs`<UiComponents::FormFieldCopy
					@contentHeading="Heading"
					@isMultiLine={{true}}
					@content="Content" />`);
		assert.ok(formFieldCopy.isPresent, 'form-field-copy component is rendered');
		assert.ok(formFieldCopy.contentContainer.isMultiLine, 'content is rendered in multiple lines');
	});
	test('should copy different content when @copyContent is provided', async function (assert) {

		await render(hbs`<UiComponents::FormFieldCopy
					@contentHeading="Heading"
					@content="Content"
					@copyContent="Copy Content" />`);
		assert.equal(formFieldCopy.contentContainer.content.text, 'Content', 'Content is rendered as expected - Display Value');
		assert.equal(formFieldCopy.contentContainer.copyButton.copyContent, 'Copy Content', 'clipboard content is as expected');
	});

	test('should copy same @content when @copyContent is not provided', async function (assert) {

		await render(hbs`<UiComponents::FormFieldCopy
					@contentHeading="Heading"
					@content="Same Content" />`);
		assert.equal(formFieldCopy.contentContainer.content.text, 'Same Content', 'Content is rendered as expected - Display Value');
		assert.equal(formFieldCopy.contentContainer.copyButton.copyContent, 'Same Content', 'clipboard content is as expected');
	});
});
