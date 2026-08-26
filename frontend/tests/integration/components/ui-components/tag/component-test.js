import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { module, test } from 'qunit';

const TAG_TEXT = 'Tag text';

module('Integration | Component | ui-components | tag', function (hooks) {
	setupRenderingTest(hooks);

	test('it should render a tag with default size/color', async function (assert) {
		this.tagText = TAG_TEXT;
		await render(hbs`<UiComponents::Tag @text={{this.tagText}} />`);

		assert.dom('.fs-el-tag').hasText(TAG_TEXT);
		assert.dom('.fs-el-tag').hasClass('thin');
		assert.dom('.fs-el-tag').hasClass('orange');
	});

	test('it should render a tag with orange/thin', async function (assert) {
		this.tagText = TAG_TEXT;
		await render(hbs`<UiComponents::Tag @text={{this.tagText}} @size="thin" @color="orange" />`);

		assert.dom('.fs-el-tag').hasText(TAG_TEXT);
		assert.dom('.fs-el-tag').hasClass('thin');
		assert.dom('.fs-el-tag').hasClass('orange');
	});

	test('it should not render an empty tag without text', async function (assert) {
		await render(hbs`<UiComponents::Tag @text={{null}} />`);
		
    assert.dom('.fs-el-tag').doesNotExist();
	});
});
