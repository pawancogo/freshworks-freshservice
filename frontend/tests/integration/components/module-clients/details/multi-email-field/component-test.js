import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from "sinon";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import Contacts from 'freshservice/tests/pages/components/module-clients/contacts';

module('Integration | Component | module-clients | details | multi-email-field', function (hooks) {
    setupRenderingTest(hooks);
    setupTranslations(hooks);
    setupMirage(hooks);
    setupSinonSandbox(hooks);

    hooks.beforeEach(async function () {
        this.store = this.owner.lookup('service:store');
    });

    test('MSP_ENV: it renders', async function (assert) {
        assert.expect(1);

        this.setProperties({
            model: { secondaryEmails : undefined },
            clientId: 2,
            update: sinon.spy()
        });
        await render(hbs`<ModuleClients::Details::MultiEmailField
            @maxCount={{4}} @model={{this.model}} @propertyName="secondaryEmails" @update={{this.update}}
        />`
        );
        await Contacts.secondaryEmailFields[0].fillText('jacksparrow@gmail.com');
        assert.ok(this.update.calledOnce, 'update function is called');
    });

    test('MSP_ENV: it renders with existing emails', async function (assert) {
        this.setProperties({
            model: { secondaryEmails: undefined },
            clientId: 2,
            update: sinon.spy()
        });
        await render(hbs`<ModuleClients::Details::MultiEmailField
            @maxCount={{4}} @model={{this.model}} @propertyName="secondaryEmails" @update={{this.update}}
        />`
        );
        assert.equal(Contacts.secondaryEmailFields.length, 1, 'One email field is present');
        await Contacts.clickAddEmailButton();
        assert.equal(Contacts.secondaryEmailFields.length, 2, 'Two email fields are present');
        await Contacts.secondaryEmailFields[1].clickRemoveEmailButton();
        assert.equal(Contacts.secondaryEmailFields.length, 1, 'One email field is present');
    });

    test('MSP_ENV: it should remove emails', async function (assert) {
        this.setProperties({
            model: { secondaryEmails: ['test1@gmail.com', 'test2@gmail.com'] },
            clientId: 2,
            update: sinon.spy()
        });
        await render(hbs`<ModuleClients::Details::MultiEmailField
            @maxCount={{4}} @model={{this.model}} @propertyName="secondaryEmails" @update={{this.update}}
        />`
        );
        assert.equal(Contacts.secondaryEmailFields.length, 2, 'Two email fields are present');
        await Contacts.secondaryEmailFields[1].clickRemoveEmailButton();
        assert.equal(Contacts.secondaryEmailFields.length, 1, 'One email field is present after removing one email field');
        await Contacts.secondaryEmailFields[0].clickRemoveEmailButton();
        assert.equal(Contacts.secondaryEmailFields.length, 1, 'last email cannot be deleted from ui');
        assert.equal(Contacts.secondaryEmailFields[0].value, '', 'Email field is empty');
    });
});
