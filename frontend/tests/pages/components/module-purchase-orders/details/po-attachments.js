import { create, isVisible, clickable, collection, text, triggerable } from 'ember-cli-page-object';
import { triggerEvent } from "@ember/test-helpers";

export default create({
	scope: '[data-test-id=po-attached-files]',
	attachmentLimitText: text('[data-test-id=po-attachment-limit]'),
	isAttachBtnVisible: isVisible('#attach_file'),
	localAttachments: collection('.attachment-list .list-file-item:not(.cloud-file)', {
		filename: text('.file-name'),
		filesize: text('.file-size'),
		hoverFile: triggerable('mouseover', ''),
		deleteFile: clickable('.delete-file'),
	}),
	cloudAttachments: collection('.attachment-list .list-file-item.cloud-file', {
		filename: text('.file-name'),
		provider: text('.file-provider-type'),
		hoverFile: triggerable('mouseover', ''),
		deleteFile: clickable('.delete-file'),
	}),
	async addAttachment(fileName, type) {
		await triggerEvent('[data-test-id=po-attached-files] input#attach_file',
			'change', { files: [new File([fileName], fileName, { type: type })] });
	}
});
