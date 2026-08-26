import Config from 'freshservice/models/fragments/widget-config/config';
import { attr } from '@ember-data/model';

export default class Approval extends Config.extend() {
  @attr('string') filterId;
}
