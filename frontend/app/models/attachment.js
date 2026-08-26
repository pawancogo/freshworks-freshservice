import Model, { attr, belongsTo } from '@ember-data/model';

export default class Attachment extends Model {
    @attr('string') content;
    @attr('number') contentUpdatedAt;
    @attr('string') contentFileName;
    @attr('number') contentFileSize;
    @attr('string') contentContentType;
    @attr('string') name;
    @attr('number') size;
    @attr('string') contentType;
    @attr('string') attachmentUrl;
    @attr('string') canonicalPath;
    @attr('date') createdAt;
    @attr('date') updatedAt;
    @attr('string') attachableType;
    @attr('number') parentId;
    @attr('boolean') active;
    @attr('date') lastModifiedAt;
    @attr('string') requestedItemName;
    @attr('boolean') hasAccess;
    @attr('string') uploadedBy;
    @attr('boolean') isRestricted;
    @attr('raw') storageMeta;

    @belongsTo('storage-app', { async: false }) storageApp;
}
