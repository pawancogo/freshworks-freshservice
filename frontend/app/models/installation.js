import Model, { attr } from '@ember-data/model';

export default class Installation extends Model {
  @attr('string') createdAt;
  @attr('string') updatedAt;
  @attr('string') installationPath;
  @attr('string') version;
  @attr('number') assetId;
  @attr('string') installedDate;
  @attr('number') applicationId;
  @attr() asset;
  @attr() user;
  @attr() department;
}
