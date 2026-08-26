import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { dasherize } from '@ember/string';

module(
  'Integration | Component | module-clients | details | details-tab-content | widget-layout',
  function (hooks) {
    setupRenderingTest(hooks);

    test('it renders', async function (assert) {
      this.set('label', 'Test Label');
      this.set('customClassNames', 'custom-class');
      this.set('ariaLabel', 'Aria Label');
      this.set('widgetBodyClass', 'widget-body-class');

      await render(hbs`
                <ModuleClients::Details::DetailsTabContent::WidgetLayout
                    @label={{this.label}}
                    @customClassNames={{this.customClassNames}}
                    @ariaLabel={{this.ariaLabel}}
                    @widgetBodyClass={{this.widgetBodyClass}}
                >
                    <div data-test-id="widget-body-content">Widget Body Content</div>
                </ModuleClients::Details::DetailsTabContent::WidgetLayout>
            `);

      assert
        .dom(`[data-test-id="widget-layout-${dasherize(this.label)}"]`)
        .exists();
      assert
        .dom(`[data-test-id="widget-layout-${dasherize(this.label)}"]`)
        .hasClass('custom-class');
      assert
        .dom(`[data-test-id="widget-layout-${dasherize(this.label)}"]`)
        .hasAttribute('aria-label', `${this.ariaLabel} ${this.label}`);
      assert.dom('.client-widget-body').hasClass('widget-body-class');
      assert
        .dom('[data-test-id="widget-body-content"]')
        .hasText('Widget Body Content');
    });
  }
);
