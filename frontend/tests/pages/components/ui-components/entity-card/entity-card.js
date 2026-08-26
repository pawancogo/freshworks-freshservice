import { clickable, create, count } from 'ember-cli-page-object';

export default create({
  hasAttachments: count('.attachment-list.valid-size-file-list .list-file-item'),
  removeAttachment: clickable('.attachment-list .list-file-item .delete-file')
})
