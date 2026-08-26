import faker from "faker";
import { Factory } from "ember-cli-mirage";

// MIME type map with corresponding file extensions
const FILE_TYPES_MAP = {
	image: { mimeTypes: ['image/png', 'image/jpeg', 'image/gif'], extensions: ['png', 'jpeg', 'gif'] },
	pdf: { mimeTypes: ['application/pdf'], extensions: ['pdf'] },
	document: { mimeTypes: ['application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'text/plain'], extensions: ['docx', 'txt'] },
	word: { mimeTypes: ['application/msword'], extensions: ['doc'] },
	video: { mimeTypes: ['application/octet-stream', 'video/mp4'], extensions: ['avi', 'mp4'] },
	sheets: { mimeTypes: ['application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'application/vnd.ms-excel'], extensions: ['xlsx', 'xls'] },
	csv: { mimeTypes: ['text/csv'], extensions: ['csv'] },
	powerpoint: { mimeTypes: ['application/vnd.ms-powerpoint', 'application/vnd.openxmlformats-officedocument.presentationml.presentation'], extensions: ['pptx'] }
};

// Get a random file type and its details
const getRandomFileType = () => {
	const category = faker.random.arrayElement(Object.keys(FILE_TYPES_MAP));
	const { mimeTypes } = FILE_TYPES_MAP[category];
	return faker.random.arrayElement(mimeTypes);
};

// Generate a file name
const generateFileName = (mimeType) => {
	const fileType = Object.values(FILE_TYPES_MAP).find(type => type.mimeTypes.includes(mimeType));
	const extension = faker.random.arrayElement(fileType.extensions);
	const prefix = faker.random.word();
	const randomNum = faker.random.number({ min: 10000, max: 99999 });
	return `${prefix}-${randomNum}.${extension}`;
};

// Generate an attachment URL based on the file name
const generateAttachmentUrl = (fileName) => `https://cdn.example.com/files/${fileName}`;

export default Factory.extend({
	id(i) {
	  return i + 1;
	},
  
	size() {
	  return faker.random.number({ min: 1000, max: 5000000 });
	},
  
	attachable_type() {
	  return faker.random.arrayElement([
		'Helpdesk::Ticket',
		'Catalog::RequestedItem',
		'Catalog::RequestedDocuments',
		'Helpdesk::Note'
	  ]);
	},
  
	content_type() {
	  return getRandomFileType();
	},
  
	name() {
	  return generateFileName(this.content_type); // Use the same file type
	},
  
	attachment_url() {
	  return generateAttachmentUrl(this.name);
	},
  
	canonical_path() {
	  return `/helpdesk/attachments/${faker.random.number({ min: 100, max: 999 })}`;
	},
  
	created_at() {
	  return faker.date.past().toISOString();
	},
  
	updated_at() {
	  return faker.date.recent().toISOString();
	},
  
	parent_id: faker.random.number({ min: 1, max: 100 }),
  
	active() {
	  return true;
	},
  
	is_restricted() {
	  return this.content_type === 'application/pdf' ? Math.random() < 0.5 : false;
	},
  
	has_access() {
	  return this.content_type === 'application/pdf' ? Math.random() < 0.5 : true;
	},
  
	uploaded_by() {
	  return faker.name.findName();
	}
});
