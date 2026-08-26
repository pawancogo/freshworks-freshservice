import { SCRIPTS } from 'freshservice/constants/injected-scripts';
const DEFAULT_FILE_SIZE_LIMIT = 25 * 1024 * 1024; // 25 MB
const FILE_SIZE_40_MB_LIMIT = 40 * 1024 * 1024 // 40MB

const CLOUD_STORAGE_INTEGRATIONS = {
	dropbox: {
		provider: 'dropbox',
		src: '/a/assets/external-js/dropbox-cloud.js',
		testId: 'dropbox-integration',
		id: SCRIPTS.dropboxjs
	},
	box: {
		provider: 'box',
		src: '/a/assets/external-js/box-cloud.js',
		testId: 'box-integration',
		id: SCRIPTS.boxjs
	},
	google_drive: {
		provider: 'google_drive',
		src: '/a/assets/external-js/google-drive-cloud.js',
		testId: 'google-drive-integration',
		id: SCRIPTS.googledrivejs
	},
	one_drive: {
		provider: 'one_drive',
		src: '/a/assets/external-js/onedrive-cloud.js',
		testId: 'one-drive-integration',
		id: SCRIPTS.onedrivejs
	}
};

// Some apps like freshrelease are not native cloud apps.
const ALLOWED_APPS = Object.keys(CLOUD_STORAGE_INTEGRATIONS);

const GOOGLE_DRIVE_AUTH_URL = 'https://www.googleapis.com/auth/drive.readonly';
const GOOGLE_AUTH = {src: '/a/assets/external-js/google-auth.js'};

const ONEDRIVE_REDIRECT_URI = '{host}/auth/onedrive/callback';

const DRAG_DROP_EVENTS_DELAY = 100;

const UNSUPPORTED_DATA_WARNINGS = {
	filesAndFolder: 'fs.form.attachfile.drop_un_supported_files_and_folders_warning',
	files: 'fs.form.attachfile.drop_un_supported_files_warning',
	folders: 'fs.form.attachfile.drop_folder_warning'
};

const CLOUD_FILE_DOWNLOAD_URL = {
	'one_drive': 'webUrl'
};

const ATTACHMENT_CAROUSEL_SUPPORTED_TYPES = ['image/jpeg', 'image/png', 'image/jpg', 'image/gif'];

const FILE_TYPES_MAP = {
	image: ['image/png', 'image/jpeg', 'image/gif'],
	pdf: ['application/pdf'],
	document: [
		'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
		'text/plain'
	],
	word: ['application/msword'],
	video: ['application/octet-stream', 'video/mp4'],
	sheets: [
		'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
		'application/vnd.ms-excel'
	],
	csv: ['text/csv'],
	powerpoint: [
		'application/vnd.ms-powerpoint',
		'application/vnd.openxmlformats-officedocument.presentationml.presentation'
	]
};

const SUPPORTED_FILE_TYPES = ['image', 'pdf'];
const PREVIEW_SUPPORTED_CONTENT_TYPES = [...FILE_TYPES_MAP.image, ...FILE_TYPES_MAP.pdf];

export {
	DEFAULT_FILE_SIZE_LIMIT,
	FILE_SIZE_40_MB_LIMIT,
	CLOUD_STORAGE_INTEGRATIONS,
	ALLOWED_APPS,
	GOOGLE_DRIVE_AUTH_URL,
	DRAG_DROP_EVENTS_DELAY,
	UNSUPPORTED_DATA_WARNINGS,
	GOOGLE_AUTH,
	ATTACHMENT_CAROUSEL_SUPPORTED_TYPES,
	ONEDRIVE_REDIRECT_URI,
	CLOUD_FILE_DOWNLOAD_URL,
	FILE_TYPES_MAP,
	SUPPORTED_FILE_TYPES,
	PREVIEW_SUPPORTED_CONTENT_TYPES
}
