import SALESFORCE_RESP, {generateEmail} from "freshservice/mirage/fixtures/salesforce";

export function httpProxySalesforce(request) {
    const bodyContain = (type) => request.requestBody.includes(type);
    const respIndex = generateEmail.emails.findIndex(bodyContain)

    const buildResponse = (resp, errorCode = 200) => ({
        "content_type": "application/json",
        "status": errorCode,
        "text": JSON.stringify(resp)
    });
    const resp = SALESFORCE_RESP[respIndex];
    if (bodyContain('FIND')) {
        return buildResponse(resp.findContactLeadFields, resp.status)
    } else if (bodyContain('SELECT')) {
        return buildResponse(resp.selectAccountFields, resp.status)
    }
}

export function getSalesforceConfig(request) {
    const { item_id } = request.queryParams;
    if (item_id) {
        const salesforceConfig = SALESFORCE_RESP.find(config => config.id === +item_id);
        if (salesforceConfig) return salesforceConfig.config;
    }
    return SALESFORCE_RESP[0].config;
}
