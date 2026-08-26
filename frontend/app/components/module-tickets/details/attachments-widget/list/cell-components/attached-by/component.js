import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { htmlSafe } from '@ember/template';
import { translateSafeArgs } from 'freshservice/utils/attachment-utils';
import svgJar from 'freshservice/helpers/svg-jar';

export default class ModuleTicketsAttachmentsWidgetAttachedByCellComponent extends Component {
	@service intl;

	get downloadUrl() {
		return `${this.args.row.canonicalPath}?download=true`;
	}

	get downloadAttachmentLabel() {
		// This is a temp solution, the proper fix should be implemented in the pirate placeholder logic within the intl service.
		return translateSafeArgs(this.intl, 'fs.form.attachfile.download_attachment_with_name', { attachment_name: this.args.row.name });
	}

	get statusTooltip() {
		const { hasAccess, storageMeta, storageApp } = this.args.row;
		// Return null if storageMeta or storageApp is not present
		if (!storageApp || !storageMeta) return null;

		const status = storageMeta?.storage_status;
		const appName = storageApp?.name;

		// Highest priority — app disabled
		if (storageApp?.isDisabled) {
			return {
				icon: status === 'upload_success' ? 'circle-tick-disabled' : 'circle-warning-fill',
				wrapperClass: status !== "upload_success" ? "disabled-storage-app-tooltip" : "",
				text: this.intl.t(
					'fs.module_admin.document_templates.esign_provider_disabled',
					{ app_name: appName }
				),
			};
		}

		// Next priority — upload success
		if (status === 'upload_success') {
			const appLabel = hasAccess ? htmlSafe(`<span class='semi-bold'>${appName}</span> ${svgJar.compute(["open-new-tab"])}`) : `<span class='semi-bold'>${appName}</span>`;
			return {
				icon: 'circle-tick-success',
				options: { interactive: true },
				tooltipClass: 'upload-status-tooltip',
				text: hasAccess ? htmlSafe(
					this.intl.t(
						'fs.module_admin.document_templates.storage_configuration.upload_status.success',
						{
							uploaded_url: storageMeta?.actual_storage_path,
							app_name: appLabel,
						}
					)
				) : htmlSafe(this.intl.t('fs.module_admin.document_templates.storage_configuration.uploaded_to', { app_name: appLabel })),
			};
		}

		// Lowest priority — upload failed
		if (status === 'upload_failed') {
			let translateKey = storageMeta.error_code === 'STORAGE_APP_DISABLED' ? 'app_disabled_failure' : 'upload_status.failure';
			return {
				icon: 'circle-warning-fill',
				text: this.intl.t(
					`fs.module_admin.document_templates.storage_configuration.${translateKey}`,
					{ app_name: appName }
				),
			};
		}

		return null;
	}
}
