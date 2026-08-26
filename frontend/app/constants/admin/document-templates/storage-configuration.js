const STORAGE_PROVIDER_NAMES = {
    SHAREPOINT: 'sharepoint_document',
    GOOGLE_DRIVE: 'gdrive_document'
};

const GOOGLE_DRIVE_ROOT_FOLDER_MY_DRIVE = 'my-drive';
const GOOGLE_DRIVE_ROOT_FOLDER_SHARED_DRIVES = 'shared-drives';

const STORAGE_ROOT_FOLDER_OPTIONS_CONFIG = {
	[STORAGE_PROVIDER_NAMES.GOOGLE_DRIVE]: [
		{ value: GOOGLE_DRIVE_ROOT_FOLDER_MY_DRIVE, labelKey: 'fs.module_admin.document_templates.storage_configuration.google_drive.my_drive', icon: 'folder' },
		{ value: GOOGLE_DRIVE_ROOT_FOLDER_SHARED_DRIVES, labelKey: 'fs.module_admin.document_templates.storage_configuration.google_drive.shared_drives', icon: 'shared-users' }
	]
};

export {
	STORAGE_PROVIDER_NAMES,
	STORAGE_ROOT_FOLDER_OPTIONS_CONFIG
};
