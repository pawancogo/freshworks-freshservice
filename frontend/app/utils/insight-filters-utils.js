const labelNameMap = { department: 'workspaces', group_id: 'groups' };

function mapEntries(entries) {
    return entries.map(function(x) {
        return { label: x.name, value: x.id };
    });
}

export function getInsightFilters(data, translate) {
    let baseFilters = [{
        label: 'fs.common.group',
        name: 'group_id',
        visible: true,
        type: 'MULTISELECT',
        choices: [],
        watch: null
    },{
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
    }];
    if (data.workspaces.length > 1) {
        baseFilters.unshift({
            label: 'fs.workspace',
            name: 'department',
            visible: false,
            type: 'MULTISELECT',
            choices: [], 
            watch: ['group_id'],
        });
    }
    baseFilters = baseFilters.map(filter => {
        return {...filter, label: translate(filter.label)};
    })
    return baseFilters.map(function(entry) {
        var tempEntry = Object.assign({}, entry);
        if(Object.keys(labelNameMap).includes(entry.name)) {
            const dataKey = labelNameMap[tempEntry.name];
            tempEntry.choices = tempEntry.choices.concat(mapEntries(data[dataKey]));
        }
        return tempEntry;
    });
}