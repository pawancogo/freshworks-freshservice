import { attr } from '@ember-data/model';
import Attachment from './attachment';

export default class StatusAttachmentModel extends Attachment {
  @attr('string') canonicalUrl;
  @attr('boolean', {
    defaultValue() {
			return false;
		}
  }) networkError;
  @attr('boolean', {
    defaultValue() {
      return false;
    }
  }) isLoading;
}
