import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";




module('Integration | Component | portal-designer/sidebar/edit/section/section-settings/background-image', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);
  
  hooks.beforeEach(function () {
    this.builder = this.owner.lookup('service:portal-builder');
    this.builder.selection.data = { styleData: { marginTop: '0px' } };
    this.builder.sendToPortal = function () {
      //do nothing
    }
    this.builder.updateStyle = function () {
      //do nothing
    }
  })

  test('should set thumbnail based on image', async function (assert) {
    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Section::SectionSettings::BackgroundImage
        @background='none, url("/assets/portal_v2/hero-left.svg") left bottom no-repeat, url("/assets/portal_v2/hero-right.svg") right bottom no-repeat, linear-gradient(356.12deg, rgb(87, 86, 209) 0%, rgb(57, 36, 167) 100%)'
      />
    `);

    assert.dom('[data-test-id="image-swatch"]').hasAttribute('style', 'background-image: url("/a/assets/images/portal-designer/banner-thumbnails/default.png")');
  });

  test('should hide controls if the image is default', async function (assert) {
    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Section::SectionSettings::BackgroundImage
        @background='none, url("/assets/portal_v2/hero-left.svg") left bottom no-repeat, url("/assets/portal_v2/hero-right.svg") right bottom no-repeat, linear-gradient(356.12deg, rgb(87, 86, 209) 0%, rgb(57, 36, 167) 100%)'
      />
    `);

    assert.dom('[data-test-id="image-size-position-controls"]').doesNotExist();
  });

  test('should hide controls if the image is initial', async function (assert) {
    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Section::SectionSettings::BackgroundImage
        @background='initial'
      />
    `);

    assert.dom('[data-test-id="image-size-position-controls"]').doesNotExist();
  });

  test('should render input and butttons to toggle overlay', async function (assert) {
    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Section::SectionSettings::BackgroundImage
        @background='initial'
      />
    `);

    assert.dom('.color-image-container').exists();
    assert.dom('[data-test-id="image-swatch"]').exists();
    assert.dom('.image-swatch').exists();
    assert.dom('.btn-mini').exists();
    assert.dom('.btn-mini').hasText('t:portal_designer.choose:()');
    assert.dom('.default-banners').doesNotExist();
    await click('.btn-mini');
    assert.dom('.default-banners').exists();
  });


  test('should render list of default images and trigger background image change', async function (assert) {
    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Section::SectionSettings::BackgroundImage
        @background='initial'
      />
    `);
    assert.dom('.btn-mini').exists();
    assert.dom('.default-banners').doesNotExist();
    await click('.btn-mini');
    assert.dom('.default-banners').exists();
    assert.dom('#radio-image-desert').exists()
    await click('#radio-image-desert')
    assert.dom('#radio-image-desert').isChecked();
  });

  test('should render file input and performs fillin of image', async function (assert) {

    this.builder.updateStyle = function(params){
      assert.equal(params.propertyName, 'background', 'property name should be background');
    };

    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Section::SectionSettings::BackgroundImage
        @background='initial'
      />
    `);

    assert.dom('.color-image-container').exists();
    assert.dom('[data-test-id="image-swatch"]').exists();
    assert.dom('.image-swatch').exists();
    assert.dom('.btn-mini').exists();
    assert.dom('.btn-mini').hasText('t:portal_designer.choose:()');
    const file = new File([''], 'example.jpg', { type: 'image/jpeg' });
    const files = [file];
    const fileInput = document.querySelector('input[type="file"]')
    const event = new Event('change', { bubbles: true });
    Object.defineProperty(event, 'target', { value: { files, value: 'example.jpg' } });
    //assert for this added in builder.updateStle
    fileInput.dispatchEvent(event);
  });

  test('should render file input and performs fillin and set default url', async function (assert) {

    this.builder.updateStyle = function(params){
      assert.equal(params.propertyName, 'background-image', 'property name should be background');
    };

    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Section::SectionSettings::BackgroundImage
        @background='test'
      />
    `);

    assert.dom('.color-image-container').exists();
    assert.dom('[data-test-id="image-swatch"]').exists();
    assert.dom('.image-swatch').exists();
    assert.dom('.btn-mini').exists();
    assert.dom('.btn-mini').hasText('t:portal_designer.choose:()');
    const file = new File([''], 'example.jpg', { type: 'image/jpeg' });
    const files = [file];
    const fileInput = document.querySelector('input[type="file"]')
    const event = new Event('change', { bubbles: true });
    Object.defineProperty(event, 'target', { value: { files, value: 'example.jpg' } });
    //assert for this added in builder updateStyle
    fileInput.dispatchEvent(event);
  });
});
