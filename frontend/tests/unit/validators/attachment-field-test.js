import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { A } from '@ember/array';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

module('Unit | Validator | attachment-field', function (hooks) {
  setupTest(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function () {
    stubCurrentAccount();
    this.store = this.owner.lookup('service:store');
    this.validator = this.owner.lookup('validator:attachment-field');
    this.options = {
      supportedTypes: '.jpg,.png,.pdf',
      maxFileCount: 1,
    }
  });

  hooks.afterEach(async function () {
    this.store.unloadAll('attachment');
    this.owner.destroy('service:store');
    this.owner.destroy('service:currentAccount');
  });

  test('Should throw invalid format error if type is not supported', function (assert) {
    const attachment = this.store.createRecord('attachment', {
      name: 'test.csv',
      size: 1000
    });
    const error = this.validator.validate(A([attachment]), this.options);
    const supportedFormats = this.options.supportedTypes.split(',').map(type => type.replace('.', '').toUpperCase()).join(', ');

    assert.equal(error, this.intl.t('fs.validation.attachment_validation.invalid_format_error', { supported_formats: supportedFormats }), 'Returns valid error message when unsupported file is present');
  });

  test('Should throw file size error if size is more than permitted', function (assert) {
    const fileSize = 41 * 1024 * 1024;
    const attachment = this.store.createRecord('attachment', {
      name: 'test.png',
      size: fileSize
    });
    const error = this.validator.validate(A([attachment]), this.options);

    assert.equal(error, this.intl.t('fs.validation.attachment_validation.file_size_limit', { size_limit: 40 }), 'Returns valid error message when file size is greater than supported');
  });

  test('Should throw file count error if number of files is more than permitted', function (assert) {
    const attachment1 = this.store.createRecord('attachment', {
      name: 'test1.png',
      size: 1000
    });
    const attachment2 = this.store.createRecord('attachment', {
      name: 'test2.png',
      size: 1000
    });
    const error = this.validator.validate(A([attachment1, attachment2]), this.options);

    assert.equal(error, this.intl.t('fs.validation.attachment_validation.count', { max_file_count: this.options.maxFileCount }), 'Returns valid error message when more than permitted files are attached');
  });

  test('Should not throw any error when valid file is present', function (assert) {
    const attachment = this.store.createRecord('attachment', {
      name: 'test.png',
      size: 1000
    });
    const result = this.validator.validate(A([attachment]), this.options);

    assert.ok(result, 'Returns no error if file is valid');
  });

});
