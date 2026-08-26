import Component from '@glimmer/component';

import { A } from '@ember/array';
import { run } from '@ember/runloop';
import { action } from "@ember/object";
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

/**
 	 * Description: Attachment Actions extends component and default actions for attachments

	 * Usage:

		 Component:
		 ```
		 export default class MyFormComponent extends AttachmentActions {

			 constructor() {
				 super(...arguments);

				 // Set the model where the attachment will be available to be updated.
				 this.setAttachmentProperties({
					 model: this.args.model
				 });
			 }
		 }
		 ```

		 Template:
		 ```
		 <UiComponents::AttachFiles
			 @cloudFiles          = {{this.cloudFiles}}
			 @attachments         = {{this.attachments}}
			 @onFileSelected      = {{this.onFileSelected}}
			 @onCloudFileSelected = {{this.onCloudFileSelected}}
			 @onUpdate            = {{this.updateAttachments}}
			 @deleteCloudFile     = {{this.deleteCloudFile}}
			 @deleteAttachment    = {{this.deleteAttachment}}
			 @onFileUpdate        = {{this.onFileUpdate}} />
		 ```

		 The default functions needed for the attachment model and attachment components will be taken care by this class.
		 This class functions can also be overridden in the component for any changes

	 * Example: Show Toaster whenever attachment is uploaded
		 ```
		 export default class MyFormComponent extends AttachmentActions {

			 constructor() {
				 super(...arguments);

				 // Set the model where the attachment will be available to be updated.
				 this.setAttachmentProperties({
					 model: this.args.model
				 });
			 }

			 @action
			 updateAttachments() {
				 this.flashMessages.success("Attachment updated!");
				 super.updateAttachments(...arguments)
			 }
		 }
		 ```
**/

export default class AttachmentActions extends Component {
	@service store;
	@tracked isAttaching = false;
	@tracked sharedAttachments = A([]);

	attachments = A([]);
	cloudFiles = A([]);

	setAttachmentProperties(options) {
		this.model = options.model;
	}

	@action
	onFileSelected(selectedFiles) {
		this.isAttaching = (this.attachments.filterBy('uploadOnProgress', true)?.length > 0);
		selectedFiles.map((item) => {
			this.attachments.pushObject(item);
		});
	}

	@action
	onCloudFileSelected(cloudFiles) {
		this.model.cloudAttachments.pushObject(cloudFiles);
		this.cloudFiles.pushObject(cloudFiles);
	}

	@action
	updateAttachments(fileIds) {
		this.isAttaching = this.attachments.filterBy('uploadOnProgress', true)?.length > 0;
		let files = this.store.peekAll('attachment').filter(file => fileIds.includes(file.id));
		this.model.set('attachments', files);
		run.next(() => {
			this.model.send('becomeDirty');
		});
	}

	@action
	deleteCloudFile(targetFile){
		this.cloudFiles.removeObject(targetFile);
		this.model.cloudAttachments.removeObject(targetFile);
	}

	@action
	deleteAttachment(targetFile){
		this.attachments.removeObject(targetFile);
	}

	@action
	onFileUpdate() {
		this.isAttaching = (this.attachments.filterBy('uploadOnProgress', true)?.length > 0);
	}

	@action
	deleteSharedFile(targetFile) {
		this.sharedAttachments.removeObject(targetFile);
	}
}
