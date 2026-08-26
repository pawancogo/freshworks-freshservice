import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, findAll } from '@ember/test-helpers';

module('Integration | Component | ui-components/app-toaster', function(hooks) {
  let flashMessages;

  setupRenderingTest(hooks);

  hooks.beforeEach(async function() {
    //We have to register any types we expect to use in this component
    const typesUsed = ['info', 'warning', 'success'];
    flashMessages = this.owner.lookup('service:flash-messages').registerTypes(typesUsed);
  });

  test('Should render one success flashMessages ', async function(assert) {
    flashMessages.success('Success message')
    // render
    await render(hbs`<UiComponents::AppToaster />`);

    // assert
    assert.dom('.alert.alert-success').exists({ count: 1 });
    assert.dom('.alert.alert-success .toaster__message').hasText("Success message");
	});

  test('Should render muiltiple flashMessages ', async function(assert) {
    flashMessages.success('Success message');
    flashMessages.success('Success message 1');
    flashMessages.danger('Danger message 2');
    // render
    await render(hbs`<UiComponents::AppToaster />`);

    // assert
    assert.dom('.alert.alert-success').exists({ count: 2 });
    assert.dom('.alert.alert-danger').exists({ count: 1 });

    // Click the second success toster.
    await click(findAll('.alert.alert-success')[1]);

    // assert
    assert.dom('.alert.alert-success').exists({ count: 1 });
    assert.dom('.alert.alert-danger').exists({ count: 1 });
	});

});
