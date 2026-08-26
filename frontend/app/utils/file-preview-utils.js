import { FILE_TYPES_MAP } from 'freshservice/constants/attachments';

const getFileType = (attachment) => {
	const contentType = attachment.contentType?.toLowerCase();
	for (const [fileType, contentTypes] of Object.entries(FILE_TYPES_MAP)) {
		if (contentTypes.includes(contentType)) {
			// Sometimes the content type of a PDF file is not set correctly in the backend,
			// so we are also checking the extension of the file name here.
			const isPdf = attachment.name?.toLowerCase().endsWith('.pdf');
			return isPdf ? 'pdf' : fileType;
		}
	}
	return '';
}

export { getFileType };
