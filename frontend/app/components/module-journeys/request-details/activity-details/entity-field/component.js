import Component from '@glimmer/component';
import { reads } from "macro-decorators";
import { SANITIZE_OPTIONS } from 'freshservice/constants/portal-designer';
import { unescapeAndSanitize } from 'freshservice/helpers/unescape-and-sanitize';

export default class EntityFieldComponent extends Component {
  @reads ('args.field') field;

  get fieldValue() {
    const value = this.args.entityData[this.field.valueKey];

    if(Array.isArray(value))
      return value.join(', ');
    
    return this.field.isContentField ? unescapeAndSanitize([value, SANITIZE_OPTIONS]) : value;
  }

  get isAttachmentField() {
    return this.field.isAttachmentField;
  }

  get hasAttachments() {
    return this.args.attachmentCount > 0;
  }
}
