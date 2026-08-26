import { tracked } from '@glimmer/tracking';

export default class BrActionState {
  @tracked hidden = null;
  @tracked editable = true;
}