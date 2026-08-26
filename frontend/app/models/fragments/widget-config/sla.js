import Config from 'freshservice/models/fragments/widget-config/config';
import { attr } from '@ember-data/model';

export default class Sla extends Config.extend() {
  @attr('string') group;
}
