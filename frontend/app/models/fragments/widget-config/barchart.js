import Config from 'freshservice/models/fragments/widget-config/config';
import { attr } from '@ember-data/model';

export default class BarChart extends Config.extend() {
  @attr('string') filterId;
  @attr('string') category;
  @attr('string') subModuleType;
  @attr() options;
}
