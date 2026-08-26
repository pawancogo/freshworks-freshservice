import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { alias } from 'macro-decorators';
import EmberObject, { action } from '@ember/object';

/**
 * This component is a render component used to render the SEO section of the Advanced tab - Customization form
 */
export default class AdminStatusPageCustomizationSeoComponent extends Component {
	@alias('args.model.settings.seo_meta') seoMeta;
	@alias('args.schema') fieldSchema;
	seoSwitchFieldOptions;

	@tracked seo = EmberObject.create({ allowSearchEngine: false });

  constructor() {
		super(...arguments);
		this.seo.set('allowSearchEngine', this.seoMeta.title || this.seoMeta.keywords || this.seoMeta.description);
		this.seoSwitchFieldOptions = {
			onToggle: this.updateSeo.bind(this),
			descriptionComponentPath: 'admin/status-page/customization/seo/description'
		};
	}

	/**
	 *
	 * @param {EmberObject} model - this.seo
	 * @param {string} propertyName - allowSearchEngine
	 * @param {boolean} value
	 * This action is used to update `allowSearchEngine`
	 */
	@action
	updateSeo(model, propertyName, value) {
		model.set(propertyName, value);
		if(!this.seo.allowSearchEngine) {
			this.seoMeta.setProperties({
				title: '',
				keywords: '',
				description: ''
			});
		}
	}
}
