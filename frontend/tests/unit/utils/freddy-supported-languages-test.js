import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { getFreddyLanguages } from 'freshservice/utils/freddy-supported-languages';

const CURRENT_USER_STUB = {language: 'ar'};
const CURRENT_ACCOUNT_STUB = { language: 'ca', secondaryLanguages: ['cs', 'da']}

module('Unit | Utility | freddy-supported-languages', function(hooks) {
  setupTest(hooks);

  test('should getFreddyLanguages return the user and account languages', function(assert) {
    assert.expect(5);
    const langs = getFreddyLanguages(CURRENT_USER_STUB, CURRENT_ACCOUNT_STUB);

    assert.ok(langs.some(lang => lang.code === 'ar'), 'should return User language');
    assert.ok(langs.some(lang => lang.code === 'ca'), 'should return Account language');
    assert.ok(langs.some(lang => lang.code === 'cs'), 'should return Secondary account language 1');
    assert.ok(langs.some(lang => lang.code === 'da'), 'should return Secondary account language 2');
    assert.equal(langs.length, 4, 'should populate the 4 mentioned languages in user/account');
  })
})
