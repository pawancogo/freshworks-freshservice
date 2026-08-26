import Application from '@ember/application';

import { initialize } from 'freshservice/initializers/ember-flash-messages';
import { /*module,*/ test, skip } from 'qunit';
import { run } from '@ember/runloop';

skip('Unit | Initializer | ember-flash-messages', function(hooks) {
  hooks.beforeEach(function() {
    this.TestApplication = Application.extend();
    this.TestApplication.initializer({
      name: 'initializer under test',
      initialize
    });

    this.application = this.TestApplication.create({ autoboot: false });
  });

  hooks.afterEach(function() {
    run(this.application, 'destroy');
  });

  // Replace this with your real tests.
  test('it works', async function(assert) {
    await this.application.boot();

    assert.ok(true);
  });
});
