import Model, { attr } from '@ember-data/model';

export default class BusinessHourModel extends Model {
  @attr('string') name;
  @attr('string') timeZone;
  @attr([]) listOfHolidays;
  @attr('string') description;
  @attr('number') workspaceId;
  @attr('boolean') isDefault;
  @attr({}) serviceDeskHours;
  @attr('date', { readOnly: true }) createdAt;
  @attr('date', { readOnly: true }) updatedAt;
}
