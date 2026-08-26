import { memberAction } from "ember-api-actions";
import { alias } from "@ember/object/computed";
import Model, { attr, belongsTo } from "@ember-data/model";

export default class Department extends Model {
    @attr('string') name;
    @alias('name') value;
    @attr('string') description;
    @attr('number') headUserId;
    @attr('number') primeUserId;
    @attr() domains;
    @attr() customFields;
    // createdAt, updatedAt, headName, primeUserName, domainNames added for marketplace data api
    @attr('date', { readOnly: true }) createdAt;
    @attr('date', { readOnly: true }) updatedAt;
    @attr('string', { readOnly: true }) headName;
    @attr('string', { readOnly: true }) primeUserName;
    @attr('string', { readOnly: true }) domainNames;

    // MSP specific attributes
    @belongsTo('workspace', { async: false }) client;

    fetchHeadUser = memberAction({
        'path': 'head-user',
        'type': 'GET',
        'urlType': 'findRecord'
    });
}
