import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { alias } from 'macro-decorators';

/**
 * This component is a render component of page-information form - Customization
 */
export default class AdminStatusPageCustomizationHeaderFooterComponent extends Component {
	@service store;

	@alias('args.model.settings.headers') headers;

	/**
	 * Gets the first header link
	 */
	get headerLink() {
		return this.headers?.firstObject;
	}
}
