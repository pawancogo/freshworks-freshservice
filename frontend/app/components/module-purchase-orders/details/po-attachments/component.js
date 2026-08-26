import Component from '@glimmer/component';
import { set, setProperties } from '@ember/object';
import { inject as service } from '@ember/service';
import { next } from '@ember/runloop';
import { reads, or } from '@ember/object/computed';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class PoAttachmentComponent extends Component {
    
    @service store;
    @service intl;
    @service flashMessages;
    @service currentAccount;

    @tracked attachmentsLoaded;
    @tracked fileSelected;

    constructor() {
        super(...arguments);
        this.attachmentLimitInfo = this.currentAccount.hasTempFeature('attachment_40mb_limit') ? 25 : 40;
        this.fileSelected =  false;
        this.attachmentsLoaded = false;
        this.loadAttachments();
    }

    @reads('args.purchaseOrder.statusActions') statusActions;
    @reads('args.purchaseOrder.attachments') attachments;
    @reads('args.purchaseOrder.cloudFiles') cloudFiles;
    @or('attachments.length', 'cloudFiles.length', 'fileSelected') showNoAttachment;
    
    get purchaseOrder() {
        return this.args.purchaseOrder;
    }

    loadAttachments() {
        this.purchaseOrder.getAllAttachments().then((data) => {
            this.store.peekAll('itilAttachment').filterBy('id').map(
                (model) => model.unloadRecord()
            );
            this.store.peekAll('cloudFile').filterBy('id').map(
                (model) => model.unloadRecord()
            );
            next(this, function () {
                this.store.pushPayload({ 'itilAttachments': data.purchase_order_attachments.attachments, 'cloudFiles': data.purchase_order_attachments.cloud_files });
               
                setProperties(this, {
                    attachments: this.store.peekAll('itilAttachment').filterBy('id'),
                    cloudFiles: this.store.peekAll('cloudFile').filterBy('id')
                })
                this.attachmentsLoaded = true;
            });
        });
    }

    @action
    onCloudFileSelected(cloudFile) {
        this.fileSelected = true;
        this.purchaseOrder.linkAttachments({
            'cloud_attachments': [cloudFile.serialize()],
        }).then((data) => {
            this.store.peekAll('cloudFile').filterBy('id').map(
                (model) => model.unloadRecord()
            );
            this.store.pushPayload({ 'cloudFiles': data.purchase_order_attachments.cloud_files });

            set(this.cloudFiles, this.store.peekAll('cloudFile').filterBy('id'));
        }).catch(() => {
            let errorMsg = this.intl.t('fs.errors.something_went_wrong');
            this.flashMessages.danger(errorMsg);
        });
    }

    @action
    updateAttachments(fileIds, type) {
        if (type === 'delete') {
            return;
        }

        let fileId;
        if (fileIds.length) {
            fileId = parseInt(fileIds.pop());
        }
        if(fileId) {
            this.purchaseOrder.linkAttachments({
                'attachment_id': fileId,
            }).catch(() => {
                let errorMsg = this.intl.t('fs.errors.something_went_wrong');
                this.flashMessages.danger(errorMsg);
            });
        }
    }

    @action
    deleteAttachment(targetFile) {
        this.attachments.removeObject(targetFile);
    }

    @action
    deleteCloudFile(targetFile){
        this.cloudFiles.removeObject(targetFile);
        targetFile.deleteRecord();
    }

    @action
    onFileSelected(selectedFiles) {
        selectedFiles.map((item) => {
            this.attachments.pushObject(item);
        });
    }
}

