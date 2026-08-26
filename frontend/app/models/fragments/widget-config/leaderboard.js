import Config from 'freshservice/models/fragments/widget-config/config';
import { attr } from '@ember-data/model';

export default class Leaderboard extends Config.extend() {
  @attr('number') workspaceId;
  @attr('string') filterId;
}
