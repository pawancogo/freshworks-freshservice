import Model, { attr } from '@ember-data/model';

export default class EsignAppModel extends Model {
  @attr('string') installedAppId;
  @attr('string') name;
  @attr('string') esignProviderName;
  @attr('string') description;
  @attr('string') iconUrl;
  @attr('boolean') esignEnabled;
  @attr('boolean') appEnabled;
  @attr('boolean') showUpgrade;

  get isDisabled() {
    return !this.esignEnabled || !this.appEnabled;
  }
}
