import Model, { attr } from '@ember-data/model';

export default class Credential extends Model {
    @attr('string') name;
    @attr('number') credentialType;
    @attr('boolean', { defaultValue: true }) active;
    @attr('string') appName;
    @attr('string') personalAccessToken;
    @attr('string') username;
    @attr('string') password;
}
