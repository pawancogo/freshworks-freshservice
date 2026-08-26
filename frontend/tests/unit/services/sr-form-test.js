import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { INPUT_TYPE_MAP } from 'freshservice/constants/common/custom-field-map';

module('Unit | Service | sr-form', function (hooks) {
    setupTest(hooks);

    hooks.beforeEach(function () {
        this.srFormService = this.owner.lookup('service:sr-form');
    });

    test('service exists', function (assert) {
        assert.ok(this.srFormService);
    });

    test('MSP_ENV: it sets skipLocationLookupLinkFromConfig to true', function (assert) {
        // Verify that skipLocationLookupLinkFromConfig is set to true
        assert.ok(
            this.srFormService.skipLocationLookupLinkFromConfig,
            'skipLocationLookupLinkFromConfig is set to true'
        );
    });

    test('should append loaner fields when item has locations', async function (assert) {
        const item = {
          ciTypeId: 0,
          locations: [],
        };
    
        const defaultFields = [{ name: 'defaultField' }];
    
        const result = await this.srFormService.concatLoanerFields(item, defaultFields);
    
        assert.ok(result.some((field) => field.name === 'defaultField'), 'Includes default fields');
    });

    test('updateCOLookupURL updates link for custom object lookup fields', function(assert) {
        // Setup
        const service = this.srFormService;
        const formId = 'form123';
        const baseURL = 'https://example.com/lookup?foo=bar';
        const conditions = JSON.stringify({ agent: [{ value: 'fieldA' }, { value: 'fieldB' }] });
				const customFieldObj = [{
                    formId,
                    fieldOptions: {
                        data_source: 'bo_custom',
                        conditions,
                    },
                    baseURL,
                    link: '',
                }]
        // Mock customField in store
        service.store.peekAll = function(modelName) {
            if (modelName === 'customField') {
                return customFieldObj;
            }
            return [];
        };

        // Mock customFields.serialize()
        const customFields = {
            serialize() {
                return {
                    fieldA: 'valueA',
                    fieldB: { id: 'valueB&C' },
                };
            }
        };

        // Field name hash
        const formServFieldNameHash = {
            fieldA: 'fieldA',
            fieldB: 'fieldB'
        };

        // Run
        service.updateCOLookupURL(customFields, formId, formServFieldNameHash);

        // Assert
        const updatedField = service.store.peekAll('customField')[0];
        assert.ok(
            updatedField.link.includes('field_hash[fieldA]=valueA'),
            'fieldA is present in the link'
        );
        assert.ok(
            updatedField.link.includes('field_hash[fieldB]=valueB%26C'),
            'fieldB&C is present in the link'
        );
        assert.ok(
            updatedField.link.startsWith(baseURL),
            'link starts with baseURL'
        );
    });

    test('setLookUpProperties configures D42 inventory data source fields correctly', async function(assert) {
        const service = this.srFormService;
        const formId = 'form123';
        const fieldLink = '/api/d42/devices';
        const conditions = JSON.stringify({
            agent: [
                { operator: 'is', name: 'status', value: 'active' },
                { operator: 'is', name: 'type', value: 'server' }
            ]
        });

        // Create a field with D42 inventory data source
        const field = {
            formservFieldName: 'device_field',
            fieldOptions: {
                data_source: '10', // D42 Assets data source
                link: fieldLink,
                conditions: conditions
            },
            set: function(property, value) {
                if (property === 'fieldOptions') {
                    this.fieldOptions = value;
                } else {
                    this[property] = value;
                }
            }
        };

        // Mock createLookUpFieldLink to return a query string
        const originalCreateLink = service.createLookUpFieldLink;
        service.createLookUpFieldLink = function(field, formId) {
            return `field_name=${field.formservFieldName}&module=service_catalog&item_id=${formId}`;
        };

        // Run
        await service.setLookUpProperties(field, formId);

        // Assert - Verify fieldOptions are set correctly
        assert.true(
            field.fieldOptions.ignoreSearchUrlPath,
            'ignoreSearchUrlPath is set to true'
        );
        assert.equal(
            field.fieldOptions.searchUrlParam,
            'advanced',
            'searchUrlParam is set to advanced'
        );
        assert.equal(
            field.fieldOptions.optionQueryPath,
            'advanced',
            'optionQueryPath is set to advanced'
        );
        assert.strictEqual(
            typeof field.fieldOptions.modifySearchQuery,
            'function',
            'modifySearchQuery is a function'
        );

        // Test modifySearchQuery function
        const testTerm = 'laptop';
        const result = field.fieldOptions.modifySearchQuery(null, '', testTerm);

        // Verify the URL is constructed correctly
        const expectedUrl = fieldLink;
        assert.equal(
            result.url,
            expectedUrl,
            'modifySearchQuery returns correct URL with mock base and field link'
        );

        // Verify the D42 query term is constructed correctly
        const expectedQuery = `name CONTAINS ("${testTerm}") AND status = active AND type = server`;
        assert.equal(
            result.term,
            expectedQuery,
            'modifySearchQuery returns correct D42 query with conditions'
        );

        // Restore original methods
        service.createLookUpFieldLink = originalCreateLink;
    });

    test('setLookUpProperties handles D42 inventory field with single condition', async function(assert) {
        const service = this.srFormService;
        const formId = 'form456';
        const fieldLink = '/api/d42/businessapps';
        const conditions = JSON.stringify({
            agent: [
                { operator: 'is', name: 'category', value: 'productivity' }
            ]
        });

        const field = {
            formservFieldName: 'app_field',
            fieldOptions: {
                data_source: '11', // D42 Business Apps data source
                link: fieldLink,
                conditions: conditions
            },
            set: function(property, value) {
                if (property === 'fieldOptions') {
                    this.fieldOptions = value;
                } else {
                    this[property] = value;
                }
            }
        };

        // Mock createLookUpFieldLink
        service.createLookUpFieldLink = function() {
            return 'field_name=app_field&module=service_catalog&item_id=form456';
        };

        // Run
        await service.setLookUpProperties(field, formId);

        // Test modifySearchQuery with single condition
        const result = field.fieldOptions.modifySearchQuery(null, '', 'email');
        const expectedQuery = `name CONTAINS ("email") AND category = productivity`;

        assert.equal(
            result.term,
            expectedQuery,
            'modifySearchQuery correctly handles single condition'
        );
    });

    test('setLookUpProperties handles D42 inventory field with empty conditions', async function(assert) {
        // Setup
        const service = this.srFormService;
        const formId = 'form789';
        const fieldLink = '/api/d42/devices';
        const conditions = JSON.stringify({
            agent: []
        });

        const field = {
            formservFieldName: 'device_field',
            fieldOptions: {
                data_source: '12', // D42 Devices data source
                link: fieldLink,
                conditions: conditions
            },
            set: function(property, value) {
                if (property === 'fieldOptions') {
                    this.fieldOptions = value;
                } else {
                    this[property] = value;
                }
            }
        };

        // Mock createLookUpFieldLink
        service.createLookUpFieldLink = function() {
            return 'field_name=device_field&module=service_catalog&item_id=form789';
        };

        // Run
        await service.setLookUpProperties(field, formId);

        // Test modifySearchQuery with no conditions
        const result = field.fieldOptions.modifySearchQuery(null, '', 'router');
        const expectedQuery = `name CONTAINS ("router")`;

        assert.equal(
            result.term,
            expectedQuery,
            'modifySearchQuery correctly handles empty conditions array'
        );
    });

    test('setLookUpProperties D42 modifySearchQuery builds query via buildD42Query', async function(assert) {
        const service = this.srFormService;
        const formId = 'form-d42-246';
        const fieldLink = '/api/d42/resources';
        const conditions = JSON.stringify({
            agent: [
                { operator: 'is', name: 'cloud', value: 'aws' }
            ]
        });

        const field = {
            formservFieldName: 'resource_field',
            fieldOptions: {
                data_source: '13', // D42 Resources - uses resource_name in buildD42Query
                link: fieldLink,
                conditions: conditions
            },
            set: function(property, value) {
                if (property === 'fieldOptions') {
                    this.fieldOptions = value;
                } else {
                    this[property] = value;
                }
            }
        };

        service.createLookUpFieldLink = function() {
            return 'field_name=resource_field&module=service_catalog&item_id=form-d42-246';
        };

        await service.setLookUpProperties(field, formId);

        assert.strictEqual(
            typeof field.fieldOptions.modifySearchQuery,
            'function',
            'modifySearchQuery is set for D42 field'
        );

        const result = field.fieldOptions.modifySearchQuery(null, '', 'my-vm');

        assert.equal(result.url, fieldLink, 'url is field link');
        assert.ok(
            result.term.includes('resource_name CONTAINS ("my-vm")'),
            'term is built by buildD42Query with resource_name for data_source 13'
        );
        assert.ok(
            result.term.includes('cloud = aws'),
            'term includes condition from conditions.agent'
        );
    });

    test('canCopyField returns false for attachment fields', function(assert) {
        const sourceField = {
            type: INPUT_TYPE_MAP.file,
            fieldOptions: {
                data_source: 'source_a'
            }
        };
        const targetField = {
            type: INPUT_TYPE_MAP.file,
            fieldOptions: {
                data_source: 'source_a'
            },
            editable: true,
            hidden: false,
            visible: true
        };

        const canCopy = this.srFormService.canCopyField(sourceField, targetField);

        assert.false(canCopy, 'attachment fields are excluded from parent-to-child copy');
    });
});
