import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class PropertiesComponent extends Component {
	@service ('portal-builder') builder;

	@tracked isImageListVisible = false;

	selection = this.builder.selection;

	get imageUrl() {
		return this.selection.get('elementProperties.imageUrl');
	}

	@action
	toggleImageList() {
		this.isImageListVisible = !this.isImageListVisible;
	}
}