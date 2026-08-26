var d42BusinessRulesUtil = {
    '10': 'assets',
    '11': 'businessapps',
    '12': 'devices',
    '13': 'resources'
};

/**
 * Maps D42 data source ID to equivalent entity name
 * @param {String} dataSourceId - The D42 data source ID
 * @returns {String|undefined} - The equivalent entity name (assets, business_services, devices, resources)
 */
d42BusinessRulesUtil.equivalentD42Entities = function(dataSourceId) {
    return d42BusinessRulesUtil[dataSourceId];
};

/**
 * Fetches labels for D42 values from the API
 * @param {Object} value - Object with entity types as keys and arrays of IDs as values
 * @returns {jQuery.Promise} - AJAX promise for the API call
 */
d42BusinessRulesUtil.fetchLabelForD42Values = function(value) {
    var url = '/api/channel/itam/config-items?';
    Object.entries(value).forEach(([key, values]) => {
        if(values.length) {
            url += `&${key}=${values.join(',')}`;
        }
    });

    return jQuery.ajax({
        url: url,
        type: 'GET'
    });
};

/**
 * Processes D42 API response and creates metadata mappings
 * @param {Object} response - API response containing D42 records
 * @param {Object} metaData - Metadata object to update with mappings
 */
d42BusinessRulesUtil.processD42Mappings = function(response, metaData) {
    var mappings = [
        { list: response.assets || [], idKey: 'asset_id', target: 'itam_assets' },
        { list: response.businessapps || [], idKey: 'businessapp_id', target: 'itam_business_services' },
        { list: response.devices || [], idKey: 'device_id', target: 'itam_devices' },
        { list: response.resources || [], idKey: 'id', target: 'itam_resources' }
    ];

    mappings.forEach(function(map){
        if(map.list.length) {
            var obj = {};
            map.list.forEach(function(item){ obj[item[map.idKey]] = map.target === 'itam_resources' ? item.resource_name : item.name; });
            metaData[map.target] = obj;
        }
    });
};

d42BusinessRulesUtil.initializeD42Records = function() {
    return {
        'assets': [],
        'devices': [],
        'resources': [],
        'services': [],
        'businessapps': []
    };
};

d42BusinessRulesUtil.processD42Condition = function(lookupFieldsOptions, fieldKey, values, d42Records) {
    var lookupFieldOption = lookupFieldsOptions[fieldKey];
    if(lookupFieldOption && d42BusinessRulesUtil.equivalentD42Entities(lookupFieldOption.data_source)) {
        var equivalentEntity = d42BusinessRulesUtil.equivalentD42Entities(lookupFieldOption.data_source);
        d42Records[equivalentEntity] = d42Records[equivalentEntity].concat(values);
        return true;
    }
    return false;
};

d42BusinessRulesUtil.extractD42RecordsFromConditions = function(conditions, lookupFieldsOptions) {
    var d42Records = d42BusinessRulesUtil.initializeD42Records();
    var hasD42Records = false;
    
    conditions.forEach((condition) => {
        if(d42BusinessRulesUtil.processD42Condition(lookupFieldsOptions, condition.name, condition.value, d42Records)) {
            hasD42Records = true;
        }
    });
    
    return {
        d42Records: d42Records,
        hasD42Records: hasD42Records
    };
};

d42BusinessRulesUtil.extractD42RecordsFromActions = function(formattedData, lookupFieldsOptions) {
    var d42Records = d42BusinessRulesUtil.initializeD42Records();
    var hasD42Records = false;
    
    formattedData.forEach((condition) => {
        if(['populate', 'remove'].includes(condition.name)) {
            if(d42BusinessRulesUtil.processD42Condition(lookupFieldsOptions, condition.value[0], condition.values, d42Records)) {
                hasD42Records = true;
            }
        }
    });
    
    return {
        d42Records: d42Records,
        hasD42Records: hasD42Records
    };
};

d42BusinessRulesUtil.processLookupValues = function(lookupRecords, hasLookupRecords, metaData) {
    return new Promise((res, rej) => {
        if(hasLookupRecords) {
            d42BusinessRulesUtil.fetchLabelForD42Values(lookupRecords).then(response => {
                d42BusinessRulesUtil.processD42Mappings(response, metaData);
                res(response);
            });
        } else {
            res();
        }
    });
};

