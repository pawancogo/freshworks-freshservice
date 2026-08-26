import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
// import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import REQUEST_DETAILS_PAGE from 'freshservice/tests/pages/components/module-journey/details';

module('Integration | Component | module-journeys-details-show/journey-widgets/journey-user-widget/component', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);

  hooks.beforeEach(function () {
    this.intl = this.owner.lookup('service:intl');
  });

  async function renderComponent() {
    await render(hbs`
     <ModuleJourneys::RequestDetails::JourneyWidgets::JourneyUserWidget
        @user = {{this.user}}
        @type	= {{this.type}}
      />`);
  }

  test('Renders the journey-request requester widget', async function (assert) {
    this.type = "requester";
    this.user = this.server.create('user', {
      displayName: 'Nick Hilton',
    });
    assert.expect(1);

    await renderComponent();
    assert.ok(REQUEST_DETAILS_PAGE.isUserWidgetVisible, 'Requester widget is visible');
  });

  test('Renders the journey-request requested-for widget', async function (assert) {
    this.type = "requestedFor";
    this.user = this.server.create('user', {
      displayName: 'Joe Hilton',
    });
    assert.expect(1);

    await renderComponent();
    assert.ok(REQUEST_DETAILS_PAGE.isUserWidgetVisible, 'Requested-For widget is visible');
  });

  test('Toggles the widget state', async function (assert) {
    this.type = "requester";
    this.user = this.server.create('user', {
      id: 1,
      jobTitle: 'L3 designer',
      displayName: 'Nick Hilton',
    });
    await renderComponent();
    assert.dom('[data-test-id="test-view-more"]').exists('The view more button is visible');
    await click('[data-test-id="test-view-more"]');
    assert.dom('[data-test-id="test-view-more"]').hasText(this.intl.t('fs.common.view_less'), 'The view less button is visible');
    await click('[data-test-id="test-view-more"]');
    assert.dom('[data-test-id="test-view-more"]').hasText(this.intl.t('fs.common.view_more'));
  });

});
