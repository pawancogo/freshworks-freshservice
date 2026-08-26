const UPLOADED_STATUS = {
	1: {
			statusLabel: "fs.service_request.manage_translation.upload_status.uploading_in_progress",
			statusIcon: "info",
			statusIconClass: 'in-progress-icon size-18'
	},
	2: {
		statusLabel: "fs.form.attachfile.failed",
		statusIcon: "danger",
		statusIconClass: 'failed-icon size-18'
	},
	3: {
		statusLabel: "fs.service_request.manage_translation.upload_status.outdated",
		statusIcon: "status-page-part-out",
		statusIconClass: 'outdated-icon size-16'
	},
	4: {
		statusLabel: "fs.service_request.manage_translation.upload_status.uploaded",
		statusIcon: "status-page-operational",
		statusIconClass: 'uploaded-icon size-16'
	},
	'not-uploaded': {
		statusLabel: "fs.service_request.manage_translation.upload_status.not_uploaded",
		statusIcon: "danger",
		statusIconClass: 'not-uploaded-icon size-18'
	}

	// 2:"fs.service_request.manage_translation.upload_status.",
}

const UPLOAD_STATUS_MAPPING = {
	uploading: 1,
	failed: 2,
	outdated: 3,
	uploaded: 4
}

export {
	UPLOADED_STATUS,
	UPLOAD_STATUS_MAPPING
}
