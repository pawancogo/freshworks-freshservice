import Component from '@ember/component';

import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

import ENV from 'freshservice/config/environment';
export default class HoverLazyLoaderComponent extends Component {
	isTesting = (ENV.environment === 'test');

	@tracked completeLazyRender = false;

	@action
	forceRenderLazyElement() {
		this.completeLazyRender = true;
	}
}
