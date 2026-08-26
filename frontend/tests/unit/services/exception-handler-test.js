import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { htmlSafe } from '@ember/template';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

module('Unit | Service | exception-handler', function (hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function () {
    this.exceptionHandlerService = this.owner.lookup('service:exception-handler');
    this.flashMessages = this.owner.lookup('service:flashMessages');
  });

  test('shows the error message if errors contain a message', async function (assert) {
    const errorFlashSpy = spyFlashMessage('danger');
    const errors = { errors: [{ message: 'An error occurred' }] };
    this.exceptionHandlerService.handleException(errors);

    assert.ok(await errorFlashSpy.calledOnce, 'Danger flash message was called');
    assert.ok(this.flashMessages.danger.calledWith(htmlSafe('An error occurred')), 'Correct error message was shown');
  });

  test('shows 500 error message if no error message is present', async function (assert) {
    const errorFlashSpy = spyFlashMessage('danger');
    const errors = { errors: [{ status: '500' }] };
    this.exceptionHandlerService.handleException(errors);

    assert.ok(await errorFlashSpy.calledOnce, 'Danger flash message was called');
    assert.ok(this.flashMessages.danger.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'Correct error message was shown');
  });

  test('shows translated message for status 403 if no message is present', async function (assert) {
    const errorFlashSpy = spyFlashMessage('danger');
    const errors = { errors: [{ status: '403' }] };
    this.exceptionHandlerService.handleException(errors);

    assert.ok(await errorFlashSpy.calledOnce, 'Danger flash message was called');
    assert.ok(this.flashMessages.danger.calledWith(this.intl.t('fs.errors.not_allowed')), 'Correct error message was shown');
  });

  test('uses fallbackLocaleKey if no errors are present', async function (assert) {
    const errorFlashSpy = spyFlashMessage('danger');
    this.exceptionHandlerService.handleException({});

    assert.ok(await errorFlashSpy.calledOnce, 'Danger flash message was called');
    assert.ok(this.flashMessages.danger.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'Correct error message was shown');
  });

  test('uses custom fallbackLocaleKey if provided', async function (assert) {
    const errorFlashSpy = spyFlashMessage('danger');
    const fallbackLocaleKey = 'fs.errors.service_down';
    this.exceptionHandlerService.handleException({}, fallbackLocaleKey);

    assert.ok(await errorFlashSpy.calledOnce, 'Danger flash message was called');
    assert.ok(this.flashMessages.danger.calledWith(this.intl.t('fs.errors.service_down')), 'Correct error message was shown');
  });
});
