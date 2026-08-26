import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Component | portal-designer/sidebar/edit/section/section-settings/background-image/list', function(hooks) {
  setupRenderingTest(hooks);

  test('should select rendered image', async function(assert) {
    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Section::SectionSettings::BackgroundImage::List 
        @isVisible={{true}}
        @backgroundImage='url("/a/assets/images/portal-designer/portal-banners/celebration.png")'
      />
    `);

    assert.dom('[data-test-id="image-radio"][value="celebration"]').isChecked();
  });

  test('should select none if the image is initial', async function(assert) {
    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Section::SectionSettings::BackgroundImage::List 
        @isVisible={{true}}
        @backgroundImage='initial'
      />
    `);

    assert.dom('[data-test-id="no-image-radio"]').isChecked();
  });
});
