export function *generateEmail() {
    let i = 0;
    generateEmail.emails = [];

    while(true) {
        const email = `${i}@com`;
        generateEmail.emails.push(email);
        yield `${i}@com`
        i++;
    }
}

const emailGenerator = generateEmail();
function nextEmail() {
    return emailGenerator.next().value;
}

export default [
    {
        id: 1,
        selectAccountFields: {
            "records":[
                {
                    "attributes":{
                        "type":"Account",
                        "url":"/services/data/v35.0/sobjects/Account/0010K000020wlivQAA"
                    },
                    "Id":"0010K000020wlivQAA",
                    "Name":"FRESHSERVICE",
                    "Type":null,
                    "BillingStreet":null
                }
            ]
        },
        findContactLeadFields: [
            {
                "attributes":{
                    "type":"Contact",
                    "url":"/services/data/v35.0/sobjects/Contact/0030K000028KLNTQA4"
                },
                "Id":"0030K000028KLNTQA4",
                "Name":"FS Requester1",
                "MasterRecordId":null,
                "AccountId":"0010K000020wlivQAA",
                "LastName":"FS Requester1",
                "MobilePhone":"123"
            }
        ],
        config: {
            "widget_data":{
                "item_info":{
                    "requester":{
                        "id":15002150798,
                        "name":"Mary S",
                        "email":nextEmail() // index
                    },
                },
                "app_info":{
                    "configs":{
                        "oauth_token":"00D28000000WYCx!ARIAQPVbkU9dtcPLr5sGr29xn10QeUeeA1atltaT5.i3_WTw2IGzpYHNw8rKOCqw64DPxwo8lAUh..nMN9U.OlZFe2KdhsYt",
                        "instance_url":"https://ap6.salesforce.com",
                        "contact_fields":"Name,Id,MasterRecordId,AccountId,LastName,MobilePhone",
                        "lead_fields":"Name,Id",
                        "account_fields":"Name,Id,Type,BillingStreet",
                        "contact_labels":"","lead_labels":"",
                        "account_labels":""
                    }
                }
            }
        }
    },
    {
        id: 2,
        selectAccountFields: {
            "records":[
                {
                    "attributes":{
                        "type":"Account",
                        "url":"/services/data/v35.0/sobjects/Account/0010K000020wlivQAA"
                    },
                    "Id":"0010K000020wlivQAA",
                    "Name":"FRESHSERVICE",
                    "Type":null,
                    "BillingStreet":null
                },
                {
                    "attributes":{
                        "type":"Lead",
                        "url":"/services/data/v35.0/sobjects/Account/0010K000020wlivQAA"
                    },
                    "Id":"0010K000020wlivQAA",
                    "Name":"FRESHSERVICE",
                    "Type":null,
                    "BillingStreet":null
                }
            ]
        },
        findContactLeadFields: [
            {
                "attributes":{
                    "type":"Contact",
                    "url":"/services/data/v35.0/sobjects/Contact/0030K000028KLNTQA4"
                },
                "Id":"0030K000028KLNTQA4",
                "Name":"FS Requester1",
                "MasterRecordId":null,
                "AccountId":"0010K000020wlivQAA",
                "LastName":"FS Requester1",
                "MobilePhone":"123"
            }
        ],
        config: {
            "widget_data":{
                "item_info":{
                    "requester":{
                        "id":15002150798,
                        "name":"Praveen",
                        "email":nextEmail()
                    },
                },
                "app_info":{
                    "configs":{
                        "oauth_token":"00D28000000WYCx!ARIAQPVbkU9dtcPLr5sGr29xn10QeUeeA1atltaT5.i3_WTw2IGzpYHNw8rKOCqw64DPxwo8lAUh..nMN9U.OlZFe2KdhsYt",
                        "instance_url":"https://ap6.salesforce.com",
                        "contact_fields":"Name,Id,MasterRecordId,AccountId,LastName,MobilePhone",
                        "lead_fields":"Name,Id",
                        "account_fields":"Name,Id,Type,BillingStreet",
                        "contact_labels":"",
                        "lead_labels":"",
                        "account_labels":""
                    }
                }
            }
        }
    },
    {
        id: 3,
        selectAccountFields: {
            "records":[
                {
                    "attributes":{
                        "type":"Account",
                        "url":"/services/data/v35.0/sobjects/Account/0010K000020wlivQAA"
                    },
                    "Id":"0010K000020wlivQAA",
                    "Name":"FRESHSERVICE",
                    "Type":null,
                    "BillingStreet":null,
                    "Street": "Street", 
                    "State": "State", 
                    "City": "City", 
                    "Country": "Country", 
                },
                {
                    "attributes":{
                        "type":"Lead",
                        "url":"/services/data/v35.0/sobjects/Account/0010K000020wlivQAA"
                    },
                    "Id":"0010K000020wlivQAA",
                    "Name":"FRESHSERVICE",
                    "Type":null,
                    "BillingStreet":null
                }
            ]
        },
        findContactLeadFields: [
            {
                "attributes":{
                    "type":"Contact",
                    "url":"/services/data/v35.0/sobjects/Contact/0030K000028KLNTQA4"
                },
                "Id":"0030K000028KLNTQA4",
                "Name":"FS Requester1",
                "MasterRecordId":null,
                "AccountId":"0010K000020wlivQAA",
                "LastName":"FS Requester1",
                "MobilePhone":"123",
                "MailingStreet": "MailingStreet", 
                "MailingState": "MailingState", 
                "MailingCity": "MailingCity", 
                "MailingCountry": "MailingCountry",
            }
        ],
        config: {
            "widget_data":{
                "item_info":{
                    "requester":{
                        "id":15002150798,
                        "name":"Praveen",
                        "email": nextEmail()
                    },
                },
                "app_info":{
                    "configs":{
                        "oauth_token":"00D28000000WYCx!ARIAQPVbkU9dtcPLr5sGr29xn10QeUeeA1atltaT5.i3_WTw2IGzpYHNw8rKOCqw64DPxwo8lAUh..nMN9U.OlZFe2KdhsYt",
                        "instance_url":"https://ap6.salesforce.com",
                        "contact_fields":"Name,Id,MasterRecordId,AccountId,LastName,MobilePhone,Address",
                        "lead_fields":"Name,Id,MasterRecordId,AccountId,LastName,MobilePhone,Address",
                        "account_fields":"Name,Id,MasterRecordId,AccountId,LastName,MobilePhone,Address",
                        "contact_labels":"Name,Id,Master Record Id,Account Id,Last Name,Mobile Phone,Formatted Address",
                        "lead_labels":"Name,Id,Master Record Id,Account Id,Last Name,Mobile Phone,Formatted Address",
                        "account_labels":"Name,Id,Master Record Id,Account Id,Last Name,Mobile Phone,Formatted Address"
                    }
                }
            }
        }
    },
    getTemplate(500, nextEmail(), 500, "Internal error"),
    getTemplate(6, nextEmail(), 200, null, {records: []}, []), // no data available
    {
        id: 4,
        selectAccountFields: {
            "records":[]
        },
        findContactLeadFields: [
            {
                "attributes":{
                    "type":"Contact",
                    "url":"/services/data/v35.0/sobjects/Contact/0030K000028KLNTQA4"
                },
                "Id":"0030K000028KLNTQA4",
                "Name":"FS Requester1",
                "Email":"test@example.com",
                "Account":{
                    "Name":"FS1"
                }
            }
        ],
        config: {
            "widget_data":{
                "item_info":{
                    "requester":{
                        "id":15002150798,
                        "name":"Praveen",
                        "email": nextEmail()
                    },
                },
                "app_info":{
                    "configs":{
                        "oauth_token":"00D28000000WYCx!ARIAQPVbkU9dtcPLr5sGr29xn10QeUeeA1atltaT5.i3_WTw2IGzpYHNw8rKOCqw64DPxwo8lAUh..nMN9U.OlZFe2KdhsYt",
                        "instance_url":"https://ap6.salesforce.com",
                        "contact_fields":"Name,Email,Account.Name",
                        "lead_fields":"Name",
                        "account_fields":"",
                        "contact_labels":"Full Name,Email Address,Account Name",
                        "lead_labels":"Name",
                        "account_labels":""
                    }
                }
            }
        }
    },
]

function getTemplate(id, email, errorCode=200, error, templateAccount=null, templateContact=null) {
    return ({
        id: id,
        status: errorCode,
        selectAccountFields: templateAccount ? templateAccount: {result: error, status: errorCode},
        findContactLeadFields: templateContact ? templateContact: {result: error, status: errorCode},
        config: {
            "widget_data":{
                "item_info":{
                    "requester":{
                        "id":15002150798,
                        "name":"Praveen",
                        "email": email
                    },
                },
                "app_info":{
                    "configs":{
                        "oauth_token":"00D28000000WYCx!ARIAQPVbkU9dtcPLr5sGr29xn10QeUeeA1atltaT5.i3_WTw2IGzpYHNw8rKOCqw64DPxwo8lAUh..nMN9U.OlZFe2KdhsYt",
                        "instance_url":"https://ap6.salesforce.com",
                        "contact_fields":"Name,Id,MasterRecordId,AccountId,LastName,MobilePhone,Address",
                        "lead_fields":"",
                        "account_fields":"",
                        "contact_labels":"Name,Id,Master Record Id,Account Id,Last Name,Mobile Phone,Formatted Address",
                        "lead_labels":"",
                        "account_labels":""
                    }
                }
            }
        }
    })
}