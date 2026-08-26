import Component from "@glimmer/component";
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { 
    crmAppsEnum, 
    salesforceFieldTypeEnum,
    contactAddressFields, 
    accountAddressField,
    addressHash,
    findContactLeadFields,
    findAccountFieldsByCompany,
    selectAccountFields
} from 'freshservice/constants/mkp-integrations/salesforce';

// Centralised helpers for dot-notation field names
// Converts "Account.Name" -> "Account_Name" (safe key for Ember's get helper)
const toSafeKey = (field) => field.replace(/\./g, '_');
// Converts "Account.Name" -> "Account Name" (human-readable fallback label)
const toFallbackLabel = (field) => field.replace(/\./g, ' ');

export default class SalesForceRequesterInfo extends Component {
    @service intl;
    @service fetch;
    @service('native-integration') integrationProxy;

    salesforceConfig; // object contain config of salesfoce
    crmErrorMessage;

    // object mapping { field: label }
    contactLabelByField;
    leadLabelByField;
    accountLabelByField;

    get ticketModuleId() {
        // 1 refer to tickets
        return 1; // TODO: refactor dynamically 
    }

    constructor() {
        super(...arguments);
        if (!this.args.salesforceFields?.length) {
            this.loadSalesForce.perform();
        }
    }

    // load salesforce task, drop new consecutive request
    @task(function* () {
            const salesforceFields = yield this.fetchSalesforceResources();
            this.args.salesforceFieldsUpdated(salesforceFields);
    })
    .drop() 
    loadSalesForce;

        // fetch salesforce data, main fn to load config, token and data
    async fetchSalesforceResources() {
        try {
            await this.fetchSalesforceConfig(this.ticketModuleId, this.args.ticketModelId);

            let results = await this.fetchSalesforceData();
            return this.parseAllContacts(this.flatArray(results))
        } catch(err) {
            this.crmErrorMessage = this.handleError(err, { 
                appName: crmAppsEnum.salesforce, 
                domain: this.salesforceConfig.domain
            });
            return;
        }
    }

    // error handler for salesforce native integration
    handleError(err, { appName, domain }) {
        const options = {
            appName, domain,
            errorMessage: err.message,
        }
        options.appName = this.intl.t(`fs.native-integrations.${appName.toLowerCase()}.app_name`, options)
        switch(err.status) {
            case 403:
                return this.intl.t("fs.native-integrations.common.request_forbidden", options);
            case 502:
                return this.intl.t("fs.native-integrations.common.bad_gateway_server", options);
            case 504:
                return this.intl.t("fs.native-integrations.common.gateway_timeout_server", options);
            case 500:
                return this.intl.t("fs.native-integrations.common.internal_server", options);
            case 404:
                return this.intl.t("fs.native-integrations.common.not_found",options);
            default:
                if(err.message.includes('invalid_grant')) { // Invalid Error token
                    options.errorMessage =  this.intl.t(`fs.native-integrations.${appName.toLowerCase()}.expired_token`);
                }
                return this.intl.t("fs.native-integrations.common.default_error_message", options);
        }
    }

    // replace fields, intead of just address field, fetch all address fields
    //  newFields can be contactAddressFields or accountAddressField
    updateAddressField(fields, newFields) {
        if(!fields?.length) return ["Name"];
        const fieldsArr = fields
        const i = fieldsArr.findIndex(field => field === 'Address');
        if (i >= 0) fieldsArr.splice(i, 1, ...newFields)
        return fieldsArr;
    }

    async fetchSalesforceConfig(moduleId, displayId) {
        const resp = await  this.integrationProxy.getIntegratedResourcesData('salesforce', moduleId, displayId)
        const { 
            "app_info": { configs }, // destructure; app_info.configs
            "item_info": { requester } // destructure; item_info.requester
        } = resp.widget_data;
        // backend give fields and labels in string separated by comma, so convering to list
        const splitByComma = (str) => str ? str.split(",") : [];

        const contactFields= splitByComma(configs.contact_fields);
        const contactLabels= splitByComma(configs.contact_labels);
        const leadFields= splitByComma(configs.lead_fields);
        const leadLabels= splitByComma(configs.lead_labels); 
        const accountLabels= splitByComma(configs.account_labels); 
        const accountFields= splitByComma(configs.account_fields);

        this.salesforceConfig = {
            domain: configs.instance_url, 
            reqEmail: requester.email,
            reqCompany: requester.company_name,
            reqName: requester.name,
            contactFields, contactLabels, 
            leadFields, leadLabels, 
            accountFields, accountLabels 
        }

        this.contactLabelByField = this.mapFieldLabels(contactFields, contactLabels);
        this.leadLabelByField = this.mapFieldLabels(leadFields, leadLabels);
        this.accountLabelByField = this.mapFieldLabels(accountFields, accountLabels);

        return resp;
    }

    // parse data & if address field, add formatted address there
    parseContact(contact, fields, addressFields) {
        if (!fields) return {};

        // nestedAddressObject handles nested address fields (like 'OtherAddress', 'MailingAddress'), where their subfields (additionalAddressSubFields) are combined into a comma-separated string,
        // unlike flat fields on the contact object for `Address`.
        const getFormattedAddress = (nestedAddressObject, addressKeys) => addressKeys.map((key) => (nestedAddressObject ? nestedAddressObject[key] : contact[key])).filter(Boolean).join(', ') || null;
        const parsedContact = {};
        addressHash['Address'] = addressFields;

        // take only those key values from contact to parsedObject, 
        // which exist in fields
        fields.forEach((field) => {
            if (addressHash[field]) {
                // The condition field !== 'Address' ? contact[field] : null ensures we pass null for the 'Address' field,
                // which is handled separately by combining flat contact fields (contactAddressFields or accountAddressField) into a comma-separated string.
                parsedContact[field] = getFormattedAddress(field !== 'Address' ? contact[field] : null, addressHash[field]);
            } else {
                // Handle dot-notation relationship fields (e.g., Account.Name -> contact.Account.Name)
                // Store under safe key (dots replaced with underscores) because Ember's get helper
                // treats dot-notation as nested path: get(obj, 'Account.Name') = obj.Account.Name
                const parts = field.split('.');
                const safeKey = toSafeKey(field);
                const resolved = parts.length > 1
                    ? parts.reduce((obj, key) => obj?.[key], contact) ?? null
                    : contact[field] ?? null;
                parsedContact[safeKey] = resolved;
            }
        });
        return parsedContact;
    }

    /**
     * 
     * @param urlFn template Fn, return generated template  
     * @param options url string dynamic attributes
     * @returns string
     */
    formatMessage(urlFn, options) {
        return urlFn(options);
    }

    // create url and fetch salesforce data
    fetchSalesforceData() {
        let { contactFields, leadFields, accountFields } = this.salesforceConfig;

        contactFields = this.updateAddressField([...contactFields], contactAddressFields);
        leadFields = this.updateAddressField([...leadFields], accountAddressField);
        accountFields = this.updateAddressField([...accountFields], accountAddressField);

        const httpReqs = [];

        const custEmail = escape(this.salesforceConfig.reqEmail);
        const email = custEmail.replace(/-/g,'\\-');
        let url = this.formatMessage(findContactLeadFields, {
            email, contactFields: contactFields.join(","), leadFields: leadFields.join(",")
        });
        
        httpReqs.push(this.fetchProxyResource(url));

        let company = this.salesforceConfig.reqCompany; // customer company
        if (this.salesforceConfig?.accountFields?.length > 0) {
            if (company?.length > 0) {
                company = company.replace(/\W/g,' ').replace(/\s+/g, ' ');
                const url = this.formatMessage(findAccountFieldsByCompany, {
                    company, accountFields: accountFields.join(",") 
                })
                httpReqs.push(this.fetchProxyResource(url));
            } else {
                const url = this.formatMessage(selectAccountFields, {
                    accountFields: accountFields.join(","), custEmail
                })
                httpReqs.push(this.fetchProxyResource(url)
                    .then(resp => resp.records));

            }
        }
        return Promise.all(httpReqs)
    }

    flatArray(nestedArr) {
        return nestedArr.reduce((acc, curr) => [...acc, ...curr], []);
    }

    parseAllContacts(contacts) {
        const fieldsByType = {
            [salesforceFieldTypeEnum.contact]: { 
                fields: this.salesforceConfig.contactFields, 
                labels: this.contactLabelByField,
                // not using postal code in formatted address
                addressFields: contactAddressFields.slice(0, -1)
            },
            [salesforceFieldTypeEnum.lead]: {
                fields: this.salesforceConfig.leadFields, 
                labels: this.leadLabelByField,
                addressFields: accountAddressField.slice(0, -1)
            },
            [salesforceFieldTypeEnum.account]: {
                fields: this.salesforceConfig.accountFields,
                labels: this.accountLabelByField,
                addressFields: accountAddressField.slice(0, -1)
            }
        }

        return contacts.map(contact => {
            let { fields, addressFields, labels } = fieldsByType[contact?.attributes?.type];
            const parsedContact = this.parseContact(contact, fields, addressFields);

            // removing Name as it will be already there as title in UI
            // Normalize dot-notation field names to underscore keys (matches parseContact + mapFieldLabels)
            const fieldsWithoutName = fields
                .filter(field => field !== 'Name')
                .map(field => toSafeKey(field));
            parsedContact.contactUrl = `${this.salesforceConfig.domain}/${contact.Id}`;
            parsedContact.url = contact?.attributes?.url;
            parsedContact.type = contact?.attributes?.type;
            parsedContact.labels = labels;
            parsedContact.fields = fieldsWithoutName;
            
            return parsedContact;
        })
    }

    async fetchProxyResource(url) {
        const options = {
            domain: this.salesforceConfig.domain,
            use_server_password: true,
            app_name: 'salesforce'
        }
        const payload = {
            rest_url: url, 
            method: 'get'
        }
        const result = await this.integrationProxy.proxyRequest(options, payload)
        const parsedResult = this.tryJsonParse(result.text);

        if (this.hasError(result)) this.handleProxyError(result, parsedResult);

        return parsedResult;
    }

    // return bool, if resp statusCode is not in range of 200 to 300.
    hasError(resp) {
        return !(resp.status >= 200 && resp.status < 400);
    }

    // update error message and throw error
    handleProxyError(error, parsedResult) {
        const message = parsedResult === null 
            ? error.text
            : (parsedResult.result || parsedResult[0].message);
        error.message = message;
        throw error; // will be handled in catch block
    }

    // not throw error, if parsing wrong value, or structure
    tryJsonParse(val) {
        try {
            return JSON.parse(val);
        } catch(_) {
            return null;
        }
    }

    // map fields based on labels
    mapFieldLabels(fields, labels) {
        const fieldLabels = {};
        const fieldsArr = fields;
        // no labels until re enabled, defaults to field-name for existing sf users
        const labelsArr = labels?.length != 0 ? labels: fieldsArr;

        for (let i=0; i<fieldsArr.length; i++){
            // Fall back to humanized field name when label is missing or undefined
            // e.g. "Account.Name" -> "Account Name", "AccountId" -> "AccountId"
            const fallback = toFallbackLabel(fieldsArr[i]);
            // Use underscore key so Ember's get helper doesn't treat dot as nested path
            const safeKey = toSafeKey(fieldsArr[i]);
            fieldLabels[safeKey] = labelsArr[i] || fallback;
        }
        return fieldLabels;
    }
}