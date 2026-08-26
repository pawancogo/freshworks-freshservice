import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class UiComponentsAttachFilesAttachmentListContainerComponent extends Component {
	@service intl;
	
	get invalidFileTypeError() {
		const allowedAttachmentExts = this.args.allowedAttachmentExts;
		const allowedAttachmentExtsCount = allowedAttachmentExts.length;
		return this.intl.t('fs.form.attachfile.invalid_file_type', {
			count: allowedAttachmentExtsCount,
			fileType: allowedAttachmentExts[0],
			fileTypes: allowedAttachmentExts.slice(0, -1).join(', '),
			lastType: allowedAttachmentExts[allowedAttachmentExtsCount - 1]
		});
	}

}
