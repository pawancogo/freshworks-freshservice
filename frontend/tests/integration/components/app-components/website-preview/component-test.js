import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';

module('Integration | Component | app-components/website-preview', function(hooks) {
	setupRenderingTest(hooks);
  test('should render header',async function(assert) {
    await render(hbs`
    <AppComponents::WebsitePreview
      @titleName = "test status page"
      @favIconUrl = "/a/assets/images/app-common/preview-tab-header.svg">
      hello
    </AppComponents::WebsitePreview>`);
    assert.dom('.ac-preview-pane').exists();
    assert.dom('.ac-preview-pane img').exists();
    assert.dom('.ac-preview-pane .tab-header').includesText('test status page');
  });

  test('should render header without favicon image',async function(assert) {
    await render(hbs`
    <AppComponents::WebsitePreview
      @titleName = "test status page"
      @favIconUrl = "">
      hello
    </AppComponents::WebsitePreview>`);
    assert.dom('.ac-preview-pane img').doesNotExist();
    assert.dom('.ac-preview-pane .fav-icon-container').exists();
  });
  
  test('should render preview pane body',async function(assert) {
    await render(hbs`
    <AppComponents::WebsitePreview
      @titleName = "test status page"
      @favIconUrl = "/a/assets/images/app-common/preview-tab-header.svg">
      hello
    </AppComponents::WebsitePreview>`);
    assert.dom('.ac-preview-pane .preview-pane-content').includesText('hello');
  });
});