import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | portal-designer/topbar', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);

  test('it renders topbar', async function(assert) {
    let builder = this.owner.lookup('service:portal-builder');
    this.set('model', {
      "portal_version": {
      "content": {},
      "description": "1. Added New Banner \\n 2. Added new tabs",
      "id": 5,
      "portal_id": 1,
      "published_by": {
        "email": "sample@freshservice.com",
        "id": 1,
        "name": "Support"
      },
      "title": "Banner & Tabs",
      "updated_at": "2021-10-19T02:38:11+05:30",
      "draft": true
      }
    });
    builder.setCurrentModel(this.model);
    await render(hbs`<PortalDesigner::Topbar @model={{this.model}}/>`);
    assert.dom('.page-switcher').exists();
    assert.dom('.editor-status').exists();
    assert.dom('.version-options').exists();
  });
});
