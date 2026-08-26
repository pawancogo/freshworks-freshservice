import Component from '@glimmer/component';

import { inject as service } from '@ember/service';

import { task } from 'ember-concurrency';

import { guidFor } from '@ember/object/internals';

export default class FileSelectComponent extends Component {
	@service fetch;
	@service intl;
	@service flashMessages;

	get id() {
		return guidFor(this);
	}

	@task(function* (ev) {
		var formData = new FormData();
		formData.append('file', ev.currentTarget.files[0]);
		const onUpload = this.args.onUploadSuccess;
		yield fetch(`${this.fetch.host}inline_images`, {
			method: 'POST',
			headers: {'X-CSRF-Token': this.fetch.headers['X-CSRF-Token']},
			body: formData
		})
			.then(response => response.json())
			.then(data => this.handleImageUpload(data, onUpload));
	}).drop().cancelOn('deactivate') uploadImage;

	handleImageUpload(data, callback){
		if(data.error && data.error.length > 0){
			this.flashMessages.danger(this.intl.t('portal_designer.image_upload_error'));
		}else{
			callback(data.link);
		}
	}
}

