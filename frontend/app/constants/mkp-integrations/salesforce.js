const crmAppsEnum = {
    freshservice: 'freshservice', 
    salesforce: 'salesforce',
}

const salesforceFieldTypeEnum = {
    account: "Account",
    lead: "Lead",
    contact: "Contact"
}

const contactAddressFields = ["MailingStreet", "MailingState", "MailingCity", "MailingCountry","MailingPostalCode"];
const accountAddressField = ["Street", "State", "City", "Country", "PostalCode"];
const additionalAddressFields = ['OtherAddress', 'MailingAddress', 'BillingAddress', 'ShippingAddress'];
const additionalAddressSubFields = ['street', 'city', 'state', 'postalCode', 'country'];
const addressHash = additionalAddressFields.reduce((hash, field) => {
    hash[field] = additionalAddressSubFields; // Mapping each field to subfields
    return hash;
}, {});

const findContactLeadFields = ({email, contactFields, leadFields}) => 
`services/data/v35.0/search?q=FIND {${email}} `+ 
`IN EMAIL FIELDS RETURNING Contact(${contactFields}), Lead(${leadFields})`;
const findAccountFieldsByCompany = ({company, accountFields}) => 
`services/data/v35.0/search?q=FIND {${company}} `+ 
`IN NAME FIELDS RETURNING Account(${accountFields})`;
const selectAccountFields = ({accountFields, custEmail}) => 
`services/data/v35.0/query?q=SELECT ${accountFields} FROM Account `+ 
`WHERE Id IN ( SELECT AccountId FROM Contact WHERE Email = '${custEmail}' ) `;


export { 
    crmAppsEnum, 
    salesforceFieldTypeEnum, 
    contactAddressFields, 
    accountAddressField,
    addressHash,
    findContactLeadFields,    
    findAccountFieldsByCompany,
    selectAccountFields
}