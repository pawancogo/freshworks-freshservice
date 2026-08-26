import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { set } from '@ember/object';
import { BYTES_TO_MB_CONVERTER } from 'freshservice/constants/app-constants';
import { getLastFileModifiedTime } from 'freshservice/utils/attachment-utils';

export default class UiComponentsImportComponent extends Component {
	@service fetch;
	@service flashMessages;
	@service intl;

	@tracked currentStep = { value: 1, name: "upload" };
	@tracked fields = [];
	@tracked field = {};
	@tracked headers = [];
	@tracked importStatus = { "total":0 };
	@tracked file;
	@tracked overDropZone;
	@tracked hasErrors = false;
	reader;

	steps = {
		1: "upload",
		2: "mapping",
		3: "status"
	};

	importStatsToShow = [
		{
			name:'total',
			intlKey: 'fs.form.attachfile.total'
		},
		{
			name:'created',
			intlKey: 'fs.form.attachfile.created'
		},
		{
			name:'updated',
			intlKey: 'fs.common.updated'
		},
		{
			name:'failed',
			intlKey: 'fs.form.attachfile.failed'
		}
	];

	statusPollingInterval = this.args.statusPollingInterval || 30000;

	constructor() {
		super(...arguments);
		this.openImportStatus.perform();
	}

	get importSuccessState() {
		if (this.importStatus.total > 0 && this.importStatus.total === this.importStatus.failed) {
			return {
				icon: 'exclamation',
				state: 'failure',
				intlKey: 'fs.form.attachfile.failed'
			};
		} else if (this.importStatus.failed === 0) {
			return {
				icon: 'checkmark',
				state: 'success',
				intlKey: 'fs.form.attachfile.completed'
			};
		} else if (this.importStatus.total) {
			return {
				icon: 'checkmark',
				state: 'partial',
				intlKey: 'fs.form.attachfile.partial-complete'
			};
		}
		return false;
	}

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	get submitDisabled() {
		return !this.file || this.uploadFile.isRunning;
	}

	get hideFooter() {
		return this.currentStep.name === "status"
	}

	@(task(function*() {
		let res = yield this.fetch.request(this.args.pathURLs.IMPORT_STATUS_URL, {}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
		if(res.import_running){
			let currentValue = Object.keys(this.steps).find(key => this.steps[key] === "status");
			this.currentStep = { value: currentValue, name: "status" };
		}
		this.importStatus = {
			...res.import_status,
			progress: this._calculateImportProgessPercentage(res.import_status)
		}
		return res;
	}).drop()) checkImportStatus;

	@(task(function*() {
		let res = yield this.checkImportStatus.perform();

		while(res.import_running) {
			yield timeout(this.statusPollingInterval);
			res = yield this.checkImportStatus.perform();
		}

	}).drop()) openImportStatus;

	@(task(function*() {
		let body = null;
		let fileLastModifiedAt = getLastFileModifiedTime(this.file.lastModified);
		if (
			this.args.generateFieldMappingPayload &&
			typeof this.args.generateFieldMappingPayload === 'function'
		) {
			body = this.args.generateFieldMappingPayload(
				this.reader.result,
				this.file
			);
		} else {
			body = {
				content: this.reader.result,
				content_updated_at: fileLastModifiedAt,
				content_file_name: this.file.name,
				content_file_size: this.file.size,
				content_content_type: this.file.type,
			};
		}

		let res = yield this.fetch.request(this.args.pathURLs.FIELD_MAPPING_URL, {
			method: 'POST',
			body
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		})		
		this.fields = res[this.args.fieldsPath];
		this.headers = res.csv_fields;

		res[this.args.fieldsPath].forEach((field) => {
			res.csv_fields.forEach((header) => {
				if (field.label.toLowerCase().trim() === header.name.toLowerCase()) {
					this.field = {
						...this.field,
						[field.name]: header,
					};
				}
			});
		});
	}).drop())
	uploadFile;

	@(task(function*() {
		this.hasErrors = false;
		this.importStatus = { "total":0 };
		let fieldConfig;
		for(fieldConfig in this.fields){
			if(this.fields[fieldConfig]?.required && !this.field[this.fields[fieldConfig].name]){
				this.hasErrors = true;
				break;
			}
		}
		if(!this.hasErrors){
			let data = {};
			let field;
			for(field in this.field){
				data[field] = this.field[field].id;
			}

			yield this.fetch.request(this.args.pathURLs.IMPORT_URL, {
					method: 'POST',
					body: {
					fields: data
				}
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				});
			yield this.openImportStatus.perform();
		}
	}).drop()) saveMapping;

	_calculateImportProgessPercentage(importStatus = {}) {
		if (importStatus.total) {
			return (parseInt((importStatus.created + importStatus.updated + importStatus.failed) / importStatus.total)) * 100;
		} else {
			return 0;
		}
	}

	validateSelectedFileFromEvent(e, reader) {
		const { min = 1, max = 1000, maxFileSize = 1 } = this.args.validationMeta;

		if (this.file.size / BYTES_TO_MB_CONVERTER > maxFileSize) {
			this.flashMessages.danger(
				this.intl.t('fs.validation.attachment_validation.size_limit')
			);
			this.file = null;
			return;
		}

		const base64Content = e.target.result.split(',')[1]; // Extract base64 content from data URL
		const rowLength = (atob(base64Content).match(/[^\r\n]+/g) || []).length;

		if (rowLength < min) {
			this.flashMessages.danger(
				this.intl.t('fs.components.import.too_few_rows', {
					num: min,
				})
			);
			this.file = null;
		} else if (rowLength > max) {
			this.flashMessages.danger(
				this.intl.t('fs.components.import.too_many_rows', {
					num: max,
				})
			);
			this.file = null;
		} else {
			this.reader = reader;
		}
	}

	handleFileRead() {
		let reader = new FileReader();
		reader.onload = (e) => {
			if (this.args.supportAdvancedValidation) {
				this.validateSelectedFileFromEvent(e, reader);
			} else {
				this.reader = reader;
			}
		};
		reader.onerror = (e) => {
			this.flashMessages.danger(
				this.intl.t('fs.components.import.file-read-error')
			);
			console.error('FileReader error:', e);
			this.file = null;
		};
		reader.readAsDataURL(this.file);
	}

	@action
	onFileSelect({ target: { files } }) {
		this.file = files[0];
		if(this.file.type.indexOf("csv") < 0  && this.file.name.indexOf(".csv") < 0){
			this.flashMessages.danger(this.intl.t('fs.components.import.unsuported-file-type'));
			this.file = null;
		}else{
			this.handleFileRead();
		}
	}

	@action
	proceedImport() {
		let nextStep = this.currentStep.value + 1;
		switch(this.currentStep.name){
			case 'upload':
				this.uploadFile.perform();
				break;
			case 'mapping':
				this.saveMapping.perform();
				break;
		}
		if(this.steps[nextStep] && !this.hasErrors){
			this.currentStep = {value: nextStep, name: this.steps[nextStep]};
		}
	}

	@action
	onUpdateFieldMap(field, choice){
		if(choice){
			this.field = { ...this.field, [field.name]: { ...choice, id: choice.id } };
		}else{
			delete this.field[field.name];
			set(this, 'field', this.field);
		}
	}
	@action
	removeFile(){
		this.file = null;
		this.overDropZone = false;
	}
	@action
	dropItem(dragEvent){
		dragEvent.preventDefault();
		this.file = dragEvent.dataTransfer.files[0];
		if(this.file.type.indexOf("csv") < 0 && this.file.name.indexOf(".csv") < 0){
			this.flashMessages.danger(this.intl.t('fs.components.import.unsuported-file-type'));
			this.file = null;
			this.overDropZone = false;
		} else {
			this.handleFileRead();
		}
	}
	@action
	dragOver(dragEvent){
		dragEvent.preventDefault();
		//dragEvent.dataTransfer.dropEffect = "move";
		this.overDropZone = true;
	}

	@action
	dropEnter() {
		this.overDropZone = true;
	}

	@action
	dropLeave() {
		this.overDropZone = false;
	}
}
