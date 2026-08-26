import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";

module('Unit | Validator | msp-client-domains-validator', function(hooks) {
    setupTest(hooks);
    setupTranslations(hooks);

    let validator;

    hooks.beforeEach(function() {
        validator = this.owner.lookup('validator:msp-client-domains-validator');
    });

    test('it returns true when value is blank and allowBlank is true', function(assert) {
        const options = { allowBlank: true };
        const result = validator.validate('', options);

        assert.true(result, 'Returns true when value is blank and allowBlank is true');
    })

    test('it returns error message when value is not an array', function(assert) {
        assert.throws(() => {
            validator.validate('not an array', {});
        }, 'Value should be an array');
    });

    test('it returns invalid domain message for example domain: www.example.com i.e disallow www', function(assert) {
        const options = { allowBlank: true };
        const result = validator.validate(['www.example.com'], options);

        assert.equal(result, this.intl.t('fs.validation.invalid_domain_format'), 'Returns invalid domain message');
    })

    test('it returns message key passed in option for example domain: www.example.com i.e disallow www', function(assert) {
        const options = { allowBlank: true, messageKey: 'fs.validation.invalid_msp_client_domain' };
        const result = validator.validate(['www.example.com'], options);

        assert.equal(result, this.intl.t('fs.validation.invalid_msp_client_domain'), 'Returns message key passed in option');
    });

    test('it returns true for example domain: example.com', function(assert) {
        const options = { allowBlank: true };
        const result = validator.validate(['example.com'], options);

        assert.true(result, 'Returns true for example domain: example.com');
    });

    test('it returns true for subdomain: sub.example.com', function(assert) {
        const options = { allowBlank: true };
        const result = validator.validate(['sub.example.com'], options);

        assert.true(result, 'Returns true for subdomain: sub.example.com');
    });
});