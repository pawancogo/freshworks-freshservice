import { module, test } from 'qunit';
import { getInsightFilters } from 'freshservice/utils/insight-filters-utils';

module('Unit | Utility | insight-filters', function() {
    test('should return correct insight filters array', function(assert) {
        const mockData = {
            workspaces: [
                { name: 'Workspace1', id: '101' },
                { name: 'Workspace2', id: '102' }
            ],
            groups: [
                { name: 'Group1', id: '201' },
                { name: 'Group2', id: '202' }
            ]
        };
        const expectedFilters = [
            {
                label: 'fs.workspace',
                name: 'department',
                visible: false,
                type: 'MULTISELECT',
                choices: [
                    { label: 'Workspace1', value: '101' },
                    { label: 'Workspace2', value: '102' }
                ],
                watch: ['group_id']
            },
            {
                label: 'fs.common.group',
                name: 'group_id',
                visible: true,
                type: 'MULTISELECT',
                choices: [
                    { label: 'Group1', value: '201' },
                    { label: 'Group2', value: '202' }
                ],
                watch: null
            },
            {
                label: 'fs.common.metric',
                name: 'metric',
                visible: true,
                type: 'MULTISELECT',
                choices: [],
                watch: null
            },{
                label: 'fs.common.product',
                name: 'product',
                visible: false,
                type: 'MULTISELECT',
                choices: [
                    {label: 'Freshservice', value: 'Freshservice'}
                ],
                defaultValue: [{label: 'Freshservice', value: 'Freshservice'}],
                watch: ['metric']
            }
        ];
        const translate = (key) => key; 
        const result = getInsightFilters(mockData, translate);
        assert.deepEqual(result, expectedFilters, 'Filters should be populated with correct choices');
    });
    test('should not return workspaces filter when there is only one workspace', function(assert) {
        const mockData = {
            workspaces: [
                { name: 'Workspace1', id: '101' }
            ],
            groups: [
                { name: 'Group1', id: '201' },
                { name: 'Group2', id: '202' }
            ]
        };
        const expectedFilters = [
            {
                label: 'fs.common.group',
                name: 'group_id',
                visible: true,
                type: 'MULTISELECT',
                choices: [
                    { label: 'Group1', value: '201' },
                    { label: 'Group2', value: '202' }
                ],
                watch: null
            },
            {
                label: 'fs.common.metric',
                name: 'metric',
                visible: true,
                type: 'MULTISELECT',
                choices: [],
                watch: null
            },{
                label: 'fs.common.product',
                name: 'product',
                visible: false,
                type: 'MULTISELECT',
                choices: [
                    {label: 'Freshservice', value: 'Freshservice'}
                ],
                defaultValue: [{label: 'Freshservice', value: 'Freshservice'}],
                watch: ['metric']
            }
        ];
        const translate = (key) => key; 
        const result = getInsightFilters(mockData, translate);
        assert.deepEqual(result, expectedFilters, 'Filters should be populated with correct choices');
    })
  });