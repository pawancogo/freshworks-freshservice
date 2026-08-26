import Config from 'freshservice/models/fragments/widget-config/config';
import { attr } from '@ember-data/model';

export default class AvgFirstResponse extends Config.extend() {
  @attr('string') group;
}
