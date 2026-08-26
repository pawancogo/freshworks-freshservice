import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class AdminStatusPageCustomizationTitleAndIconsComponent extends Component {
	@service intl;
	
	showTitleFieldOptions;

	constructor() {
		super(...arguments);
		this.showTitleFieldOptions = {
			description: this.intl.t('fs.status_page.customization.basic.show_page_title.description')
		};
	}
}
