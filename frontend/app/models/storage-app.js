import Model, { attr } from '@ember-data/model';

export default class storageAppModel extends Model {
  @attr('string') installedAppId;
  @attr('string') name;
  @attr('string') storageProviderName;
  @attr('string') description;
  @attr('string') iconUrl;
  @attr('string') siteUrl;
  @attr('boolean') appEnabled;

  get isDisabled() {
    return !this.appEnabled;
  }
}
