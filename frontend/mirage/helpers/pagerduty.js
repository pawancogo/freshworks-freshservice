import PAGERDUTY_RESP from "freshservice/mirage/fixtures/pagerduty";

export default function pagerDutyConfig(request) {
    const { item_id } = request.queryParams;
    return PAGERDUTY_RESP[+item_id];
}