import { ADV_FILTER_DEFAULT_FIELDS, ADV_FILTER_FIELD_TYPE_MAP } from 'freshservice/constants/advanced-view-query-form';
import { shouldIncludeDataSourceForField } from 'freshservice/utils/workspace';

const LOOKUP_DATA_SOURCE_MAP = {
    locations: 1,
    agents: 3,
    assets: 4,
    all_users: 5,
    departments: 6,
    vendors: 7
}

const RULE_DOM_TYPE_TO_SEARCH_OPERATOR_MAP =  {
    NUMBER_DECIMAL: {
        is: 'is',
        is_not: 'is_not',
        greater_than_or_eql: 'is_greater_than_or_equal',
        less_than_or_eql: 'is_less_than_or_equal'
    },
    CHECKBOX: {
        is: 'is'
    },
    DEFAULT_OPERATOR_MAP: {
        is_empty: 'is_in',
        is_not_empty: 'is_not_in',
        does_not_include: 'is_not_in',
        includes: 'is_in',
        is: 'is_in',
        is_not: 'is_not_in'
    }
}

/**
 * Rule engine and search service field map
 */
const RULE_MODULE_FIELD_SEARCH_QUERY_FIELD_MAP = {
    ticket: {
        requested_parent_catalog_category: 'catalog_category_ids',
        requested_parent_catalog_item: 'catalog_item_ids',
        approval_status: 'approval_status_id'
    },
    requester: {
        vip_user: 'vip'
    }
};

const ASSOCIATED_FIELDS_EVALUATE_ON = {
    catalog_category_ids: 'service_item',
    catalog_item_ids: 'service_item'
}

const RULE_CONDITION_FIELD_TO_ADV_SEARCH_FIELD_TYPE_MAP = {
    requester_vip: 'default_requester_vip',
    requester_location_id: 'default_requester_location_id',
    requester_department_ids: 'default_requester_department_ids',
    requester_requester_group_ids: 'default_requester_requester_group_ids',
    catalog_item_ids: 'default_catalog_item_ids'
}

const CUSTOM_LOOKUP_FIELD_TYPES = ['custom_lookup', 'custom_multi_lookup'];
const CUSTOM_MULTI_SELECT_FIELD_TYPES= ['custom_multi_select_dropdown'];

const CUSTOM_LOOKUP_AND_MULTI_SELECT_TYPES = [...CUSTOM_LOOKUP_FIELD_TYPES, ...CUSTOM_MULTI_SELECT_FIELD_TYPES];

const domTypeOperatorResolver = {
   checkbox: () => RULE_DOM_TYPE_TO_SEARCH_OPERATOR_MAP.CHECKBOX,
   number: () => RULE_DOM_TYPE_TO_SEARCH_OPERATOR_MAP.NUMBER_DECIMAL,
   decimal: () => RULE_DOM_TYPE_TO_SEARCH_OPERATOR_MAP.NUMBER_DECIMAL,
   defaultResolver: () => RULE_DOM_TYPE_TO_SEARCH_OPERATOR_MAP.DEFAULT_OPERATOR_MAP
}

const getRuleConditionOperator = (rule) => {
    const operatorResolverFn = domTypeOperatorResolver[rule.domType] || domTypeOperatorResolver.defaultResolver;
    const operatorMap = operatorResolverFn();

    return operatorMap[rule?.conditionName] || rule?.conditionName;
}

const emptyOperatorValue = {
    is_empty: ['-1'],
    is_not_empty: ['-1']
}

// resolve id from the item, either string or object with id property
const resolveId = (item) => {
    return typeof item === 'string' ? item : item?.id?.toString();
}

const defaultDomTypeValueResolver = (rule) => {
    const resolvedValue = emptyOperatorValue[rule?.conditionName];
    if (resolvedValue) return resolvedValue;

    const { fieldVal } = rule;

    if (Array.isArray(fieldVal)) {
        return fieldVal.map((item) => {
            return  resolveId(item);
        });
    }

    if (typeof fieldVal === 'string') {
        return [fieldVal];
    }

    return [fieldVal?.id?.toString()];
}

const lookupTypeValueResolver = (rule) => {
    let { fieldVal } = rule;
    const resolvedEmptyValue = emptyOperatorValue[rule?.conditionName];
    if (resolvedEmptyValue) {
        fieldVal = resolvedEmptyValue
    }

    if(Array.isArray(fieldVal)) {
        return fieldVal.map((item) => {
            const id = resolveId(item);
            return { id: id }
        })
    }

    const id = resolveId(fieldVal);
    return [{ id: id }]
}

const domTypeValueResolver = {
    checkbox: (rule) => rule.fieldVal === 'selected',
    date: (rule) => rule.fieldVal,
    defaultResolver: (rule) => defaultDomTypeValueResolver(rule)
}

const fieldTypeValueResolver = {
    'location_lookup': (rule) => defaultDomTypeValueResolver(rule), // location lookup value should be in ["123"], 123 is selected id
    'auto-complete': (rule) => lookupTypeValueResolver(rule)
}

// resolve the field type that need specific value resolver, based on the rule
const getRuleFieldType = (rule) => {
    if(CUSTOM_LOOKUP_FIELD_TYPES.includes(rule.fieldType) && rule.dataSource === 'locations') {
        return 'location_lookup';
    }

    return rule.fieldType;
}


const getRuleConditionValue = ({ rule, currentAccount }) => {
    const ruleFieldType = getRuleFieldType(rule);
    // get the field type for the search query, based on the normalized field name or the field type
    const searchQueryFieldType = RULE_CONDITION_FIELD_TO_ADV_SEARCH_FIELD_TYPE_MAP[rule.normalizedFieldName] || ruleFieldType;
    // get the field type for the advanced query, based on the search query field type
    const advQueryFieldType = ADV_FILTER_FIELD_TYPE_MAP(currentAccount)[searchQueryFieldType];
    const fieldTypeValueResolverFn = fieldTypeValueResolver[advQueryFieldType || ruleFieldType] || null;
    const domTypeValueResolverFn = domTypeValueResolver[rule.domType] || domTypeValueResolver.defaultResolver;

    if(fieldTypeValueResolverFn) {
        // resolve value based on the field type value resolverFn
        return fieldTypeValueResolverFn(rule);
    }

    return domTypeValueResolverFn(rule);
}


const transformRuleEngineConditionToSearchQuery = ({ ruleEngineQuery, mainEntityName, currentAccount } ) => {
    const searchQueryHash = ruleEngineQuery?.fields?.map((rule) => {
        let queryHash = { };
        let parentEntityName = rule?.selectedParentField?.name || '';
        let fieldName = RULE_MODULE_FIELD_SEARCH_QUERY_FIELD_MAP[parentEntityName]?.[rule?.fieldName] || rule?.fieldName;

        if (CUSTOM_LOOKUP_AND_MULTI_SELECT_TYPES.includes(rule?.fieldType)) {
            const selectedInFilterConfig = rule?.selectedFieldChoice?.[0];
            const dataSourceId = LOOKUP_DATA_SOURCE_MAP[selectedInFilterConfig?.data_source] || selectedInFilterConfig?.data_source;
            fieldName = selectedInFilterConfig?.name || fieldName;
            if (dataSourceId && shouldIncludeDataSourceForField(dataSourceId, currentAccount, mainEntityName)) {
                queryHash['datasource'] = dataSourceId;
            }
        }

        if((parentEntityName && parentEntityName !== mainEntityName)) {
            // update field name with prefix with parent entity
            fieldName = `${parentEntityName}_${fieldName}`;
            // if associated entity add evaluated_on params
            queryHash['evaluate_on'] = parentEntityName;
        }

        // add if the field is part of associated fields
        const evaluatedOn = ASSOCIATED_FIELDS_EVALUATE_ON[fieldName]

        if(evaluatedOn) {
            queryHash['evaluate_on'] = evaluatedOn;
            // update parent entity as evaluate on
            parentEntityName = evaluatedOn;
        }

        const fieldType = ADV_FILTER_DEFAULT_FIELDS[parentEntityName || mainEntityName]?.includes(fieldName) ? 'default' : 'custom_field';
        const isCustomType = fieldType === 'custom_field';

        // if the field is custom field, remove account_id from the fieldName
        const normalizedFieldName = isCustomType ? fieldName.split('_').slice(0, -1).join('_') : fieldName;

        // add normalized fieldName to the rule
        rule = { ...rule, normalizedFieldName };
        queryHash = {
            ...queryHash,
            condition: normalizedFieldName,
            operator: getRuleConditionOperator(rule),
            value: getRuleConditionValue({ rule, currentAccount }),
            type: fieldType
        }
        return queryHash;
    });

    return searchQueryHash;
}

export {
    transformRuleEngineConditionToSearchQuery
}