import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click } from '@ember/test-helpers';
import { setProperties, set } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { FIELD_HEADERS } from 'freshservice/constants/business-object-constants';
import businessObjectFieldFixtures from 'freshservice/mirage/fixtures/businness-object-fields';
import FieldsListPage from 'freshservice/tests/pages/components/module-business-objects/fields-list'

const TEST_ACCOUNT = {
    features: ['business_object']
}

const MOCK_DATA = {
    boIds: [1000000175, 1000000179],
    boFields: {
        texts: [{
            fieldId: '1b0a49c4-a0fa-4744-91f4-6409f2a23c2d',
            rowOutput: {
                label: 'Text Field',
                type: 'text',
                source: '-',
                fieldName: '-',
                required: 'fs.common.yes',
                identity: 'fs.common.yes',
            }
        }],
        paragraphs: [{
            fieldId: 'e20235b8-e9c9-496f-b01e-bcea64b74797',
            rowOutput: {
                label: 'Paragraph Field',
                type: 'paragraph',
                source: '-',
                fieldName: '-',
                required: 'fs.common.yes',
                identity: 'fs.common.no',
            }
        }],
        numbers: [{
            fieldId: 'fd2984e2-eb7c-4b6c-8359-178fe32bcad8',
            rowOutput: {
                label: 'Numbers Field',
                type: 'numbers',
                source: '-',
                fieldName: '-',
                required: 'fs.common.no',
                identity: 'fs.common.no',
            }
        }],
        dates: [{
            fieldId: '674f3efb-4a33-4abb-80f9-89f74b1dda60',
            rowOutput: {
                label: 'Date Field',
                type: 'date',
                source: '-',
                fieldName: '-',
                required: 'fs.common.yes',
                identity: 'fs.common.no',
            }
        }],
        dateTimes: [{
            fieldId: 'fa2c9c3e-f2ba-4be2-a927-872e0df1c856',
            rowOutput: {
                label: 'Date Time Field',
                type: 'date-time',
                source: '-',
                fieldName: '-',
                required: 'fs.common.yes',
                identity: 'fs.common.no',
            }
        }],
        lookups: [{
            fieldId: '6ffb05b8-8b86-4210-a8d4-5dd3f3cf7cd6',
            rowOutput: {
                label: 'Lookup Field',
                type: 'lookup',
                source: 'fs.common.agents',
                fieldName: '-',
                required: 'fs.common.yes',
                identity: 'fs.common.no',
            }
        }],
        dropdowns: [{
            fieldId: 'e194bcce-1a1f-44d0-80f8-4b7bdbbc13c3',
            rowOutput: {
                label: 'Dropdown Field 1',
                type: 'dropdown',
                source: 'fs.modules.Ticket',
                fieldName: 'single value field',
                required: 'fs.common.yes',
                identity: 'fs.common.no',
            }
        }, {
            fieldId: '22c76386-491c-4b09-b2f3-281348123cc8',
            rowOutput: {
                label: 'Dropdown Field 2',
                type: 'dropdown',
                source: 'fs.common.service_item',
                fieldName: 'Memory',
                required: 'fs.common.yes',
                identity: 'fs.common.no',
            }
        }]
    }
}

function getVisibleFields(businessObject) {
    return businessObject.fields.filter((elem) => elem.visible)
}

async function renderComponent(thisRef, { businessObject }) {
    setProperties(thisRef, {
        dropdownFields: businessObjectFieldFixtures,
        showModal: thisRef.sinon.spy(),
        refreshObjectRecords: false,
        deleteBusinessObject: thisRef.sinon.spy(),
        model: businessObject,
        editDisabled: false,
    });

    await render(hbs`
        <ModuleBusinessObjects::FieldsList
            @dropdownFields={{this.dropdownFields}}
            @showModal={{this.showModal}}
            @refreshObjectRecords={{this.refreshObjectRecords}}
            @deleteObjectRecords={{this.deleteObjectRecords}}
            @deleteBusinessObject={{this.deleteBusinessObject}}
            @model={{this.model}}
            @editDisabled = {{editDisabled}}
        />
	`)
}

module('Integration | Component | module-business-objects | fields-list', function (hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupSinonSandbox(hooks);
    setupTranslations(hooks,{
        fs:{
            business_objects:{
                field_type:{
                    "text": "text",
				    "paragraph": "paragraph",
				    "date": "date",
				    "date-time": "date-time",
				    "numbers": "numbers",
				    "lookup": "lookup",
				    "dropdown": "dropdown"
                }
            }
        }
    });

    hooks.beforeEach(async function () {
        setProperties(this, {
            store: this.owner.lookup('service:store'),
            fetch: this.owner.lookup('service:fetch'),
            router: this.owner.lookup('service:router'),
            sinon: getSinonContext(),
        });
    });

    hooks.afterEach(async function () {
        this.owner.destroy('service:current-account');
    })

    test('Should render fields list with proper data', async function (assert) {
        const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);

        await renderComponent(this, { businessObject });

        assert.equal(FieldsListPage.fieldListHeaderCells.length, FIELD_HEADERS.length);
        const renderedHeaderTexts = FieldsListPage.fieldListHeaderCells.map((elem) => elem.text.trim());
        const expectedHeaderTexts = FIELD_HEADERS.map((elem) => this.intl.t("fs.business_objects.field_header." + elem));
        assert.deepEqual(renderedHeaderTexts, expectedHeaderTexts);
        assert.equal(FieldsListPage.fieldList.length, getVisibleFields(businessObject).length);
    });

    test('Should render rows with proper data', async function (assert) {
        const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);

        await renderComponent(this, { businessObject });

        Object.keys(MOCK_DATA.boFields).forEach(key => {
            MOCK_DATA.boFields[key].forEach(({ fieldId, rowOutput }) => {
                const renderedFieldRow = FieldsListPage.fieldList.filter((elem) => elem.name.trim() === rowOutput.label)[0];

                assert.equal(renderedFieldRow.name.trim(), rowOutput.label, `Should render correct 'Field Name' for field(fieldId: ${fieldId}, type: ${rowOutput.type})`);
                assert.equal(renderedFieldRow.type.trim(), rowOutput.type, `Should render correct 'Field Type' for field(fieldId: ${fieldId}, label: ${rowOutput.type})`);
                assert.equal(
                    renderedFieldRow.source.trim(),
                    rowOutput.source === '-' ? rowOutput.source : this.intl.t(rowOutput.source),
                    `Should render correct 'Data Source' for field(fieldId: ${fieldId}, label: ${rowOutput.type})`
                );
                assert.equal(
                    renderedFieldRow.fieldName.trim(),
                    rowOutput.fieldName,
                    `Should render correct 'Dropdown Field' for field(fieldId: ${fieldId}, label: ${rowOutput.type})`
                );
                assert.equal(
                    renderedFieldRow.required,
                    this.intl.t(rowOutput.required),
                    `Should render correct 'Required' value for field(fieldId: ${fieldId}, label: ${rowOutput.type})`
                );
                assert.equal(
                    renderedFieldRow.identity,
                    this.intl.t(rowOutput.identity),
                    `Should render correct 'Identity Field' for field(fieldId: ${fieldId}, label: ${rowOutput.type})`
                );
            })
        })
    })

    test('Should delete a field without confirmation, if records are empty', async function (assert) {
        const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
        const initialFieldsLength = getVisibleFields(businessObject).length;

        await renderComponent(this, { businessObject });

        assert.equal(FieldsListPage.fieldList.length, initialFieldsLength)

        await FieldsListPage.fieldList[0].hoverContent();

        assert.equal(FieldsListPage.fieldList.length, initialFieldsLength);
    })

    test('Should ask for confirmation on delete, if records exists', async function (assert) {
        const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
        businessObject.recordsCount = 3;

        await renderComponent(this, { businessObject });

        await FieldsListPage.fieldList[0].hoverContent();

        assert.notOk(FieldsListPage.deleteModal.isCancelBtnVisible);
        assert.notOk(FieldsListPage.deleteModal.isDeleteBtnVisible);
    });

    test('Should delete field after confirmation, if records exists', async function (assert) {
        const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
        businessObject.recordsCount = 3;
        const initialFieldsLength = getVisibleFields(businessObject).length;

        await renderComponent(this, { businessObject });

        assert.equal(FieldsListPage.fieldList.length, initialFieldsLength)

        await FieldsListPage.fieldList[0].hoverContent();

        assert.notOk(FieldsListPage.deleteModal.isDeleteBtnVisible);

        assert.equal(FieldsListPage.fieldList.length, initialFieldsLength);
    });

    test('Should ask for confirmation, if last field being deleted', async function (assert) {
        const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
        businessObject.fields = getVisibleFields(businessObject).slice(0, 1);

        await renderComponent(this, { businessObject });

        await FieldsListPage.fieldList[0].hoverContent();

        assert.notOk(FieldsListPage.deleteModal.isDeleteBtnVisible);
        assert.notOk(FieldsListPage.deleteModal.isCancelBtnVisible);
        assert.notOk(FieldsListPage.deleteModal.isDeleteBtnVisible);
    });

    test('Should call `deleteBusinessObject`, if last field being deleted after confirmation', async function (assert) {
        const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
        businessObject.fields = getVisibleFields(businessObject).slice(0, 1);

        await renderComponent(this, { businessObject });

        await FieldsListPage.fieldList[0].hoverContent();

        assert.notOk(FieldsListPage.deleteModal.isDeleteBtnVisible);

        assert.notOk(this.deleteBusinessObject.calledOnce);
    });

    test('Should call `showModal` prop function on row click', async function (assert) {
        const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);

        await renderComponent(this, { businessObject });

        await FieldsListPage.fieldList[6].click();

        assert.ok(this.showModal.calledOnce);
    });

    test('Should show error flash on deleteField model save', async function (assert) {
        this.server.put('/api/_/custom_objects/:id', { errors: [] }, 500);
        const errorFlash = spyFlashMessage('danger');

        const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);

        await renderComponent(this, { businessObject });

        await FieldsListPage.fieldList[0].hoverContent();

        assert.notOk(errorFlash.calledOnce);
    });

    test('Should show the proper removed-label if source of the dropdown field is deleted', async function (assert) {
        const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
        const field = businessObject.fields.findBy("_id", MOCK_DATA.boFields.lookups[0].fieldId);
        field.removed = true;

        await renderComponent(this, { businessObject });

        assert.equal(
            FieldsListPage.getRemovedFieldLabel(field.name).get(),
            this.intl.t("fs.business_objects.source_field_with_archived_error_msg"),
        );
    });

    test('Should show the proper removed-label for feature `ticket_field_archival`, if source of the dropdown field is deleted', async function (assert) {
        stubCurrentAccount(TEST_ACCOUNT);

        const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[1]);
        const field = businessObject.fields.findBy("_id", MOCK_DATA.boFields.lookups[0].fieldId);
        field.removed = true;

        await renderComponent(this, { businessObject });

        assert.equal(
            FieldsListPage.getRemovedFieldLabel(field.name).get(),
            this.intl.t("fs.business_objects.source_field_with_archived_error_msg"),
        );
    });

    test('Should set deleteObjectRecords to true after deletion (with flag custom_objects_ux_enhancements)', async function(assert) {
        stubCurrentAccount({
          features: ['business_object']
        });
        const businessObject = await this.store.findRecord('business-object', MOCK_DATA.boIds[0]);
        set(this, 'deleteObjectRecords', false);
        await renderComponent(this, { businessObject });

        assert.dom('.field-list-wrapper .grouped-field-action .ember-basic-dropdown-trigger button').exists();
        await click('.field-list-wrapper .grouped-field-action .ember-basic-dropdown-trigger button');
        await click('.basic-dropdown-item[data-test-id="fl-delete"]');
        await click('.delete-bo-modal .btn-danger');
        assert.true(this.deleteObjectRecords, 'deleteObjectRecords should be set to true after deletion');
    });
});
