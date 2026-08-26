import Component from '@glimmer/component';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';

export default class UploadedFilePreviewComponent extends Component {
	@reads('args.files') files;
	@reads('args.options') options;
	@reads('args.disabled') disabled;
	@reads('args.onAfterFileChange') onAfterFileChange; //Notify fs-form-serv of the change so it can trigger formFieldUpdate

	get uploadedFileCount() {
		const defaultCount = 0;
		return this.files?.reduce((count, file) => {
			if (!file.limitError && !file.failed && !file.networkError){
				count++;
			}
			return count;
		}, defaultCount) || defaultCount;
	}

	@action
	retry(file){
		this.options?.onFileUpload?.(file);
	}

	@action
	deleteFile(file) {
		this.options?.onRemove?.(file);
		this.onAfterFileChange?.();
	}

	@action
	removeAll() {
		while (this.files.length > 0) {
			const file = this.files.objectAt(0);
			this.options?.onRemove?.(file);
		}
		this.onAfterFileChange?.();
	}
  
}
