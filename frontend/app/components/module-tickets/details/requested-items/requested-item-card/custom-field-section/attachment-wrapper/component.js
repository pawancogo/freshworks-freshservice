import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
export default class ModuleTicketsDetailsRequestedItemsRequestedItemCardCustomFieldSectionComponent extends Component {

  @service store
  @tracked attachmentsList = [];

  constructor(owner, args) {
    super(owner, args);
    this.updateAttachmentsList();
  }

  // Build the list of attachments for the given field:
  @action
  updateAttachmentsList() {
    const fieldName = this.args.fieldName;
    const cf = this.args.reqItemCustomFields;
    // - While fetchCustomAttachmentFields is running, use the raw attachment objects for immediate rendering.
    // After the task completes, hydrate each attachment from the Ember Data store ('attachment') using peekRecord to support download and preview.
    const list = cf?.[fieldName].map(attachment=> this.args.fetchCustomAttachmentFieldsTaskRunning ? {...attachment, isValid: true} : this.store.peekRecord('attachment', attachment.id));
    this.attachmentsList = Array.isArray(list) ? list : [];
  }

  get canDelete() {
    const required = this.args.field?.required;
    const count = this.attachmentsList.length;
    return required ? count > 1 : true;
  }

  @action
  deleteAttachment(targetFile) {
    this.attachmentsList = this.attachmentsList.filter(a => a !== targetFile);
  }

  @action
  onClickAttachment(attachment) {
    this.args.onClickAttachment?.({ attachments: this.attachmentsList }, attachment);
  }
}
