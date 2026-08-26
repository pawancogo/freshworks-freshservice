import Component from '@glimmer/component';
import { reads } from "macro-decorators";

const ENTITY_FIELDS = [
  { key: 'from', labelKey: 'fs.common.from', valueKey: 'emailFrom' },
  { key: 'to', labelKey: 'fs.common.to', valueKey: 'emailTo' },
  { key: 'cc', labelKey: 'fs.common.cc', valueKey: 'emailCc' },
  { key: 'subject', labelKey: 'fs.common.subject', valueKey: 'emailSubject' },
  { key: 'body', labelKey: 'fs.common.body', valueKey: 'emailBody', isContentField: true },
  { key: 'attachments', valueKey: 'emailAttachments', isAttachmentField: true }
];

export default class EmailEntityComponent extends Component {

  @reads('args.entityData') entityData;

  entityFields = ENTITY_FIELDS;

  get attachmentCount() {
    return this.entityData?.emailAttachments?.length || 0;
  }

  get formattedAttachments() {
    const attachments = this.entityData?.emailAttachments || [];
    return attachments.map(attachment => ({
      id: attachment.id,
      name: attachment.name,
      size: attachment.size,
      canonicalPath: attachment.attachment_url,
      contentType: attachment.content_type
    }));
  }

}
