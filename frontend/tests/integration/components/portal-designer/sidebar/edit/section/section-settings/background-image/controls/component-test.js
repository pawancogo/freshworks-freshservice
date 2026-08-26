import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Component | portal-designer/sidebar/edit/section/section-settings/background-image/controls', function(hooks) {
  setupRenderingTest(hooks);

  test('should check fit to section radio if the size is fit', async function(assert) {
    await render(hbs`
			<PortalDesigner::Sidebar::Edit::Section::SectionSettings::BackgroundImage::Controls 
				@backgroundSize="cover"
				@backgroundPosition="initial"
			/>
		`);

		assert.dom('[data-test-id="radio-fit"]').isChecked();
		assert.dom('[data-test-id="custom-size-controls"]').doesNotExist();
  });

	test('should update controls based on size and position', async function(assert) {
		await render(hbs`
			<PortalDesigner::Sidebar::Edit::Section::SectionSettings::BackgroundImage::Controls 
				@backgroundSize="90%"
				@backgroundPosition="20% 30%"
			/>
		`);

		assert.dom('#radio-custom').isChecked();
		assert.dom('[data-test-id="custom-size-controls"]').exists();
		assert.dom('[data-test-id="size-input"]').hasValue('90');
		assert.dom('[data-test-id="position-x-input"]').hasValue('20');
		assert.dom('[data-test-id="position-y-input"]').hasValue('30');
	});
});
