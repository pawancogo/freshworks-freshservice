import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

export default class AdminStatusPagePreviewPreviewHeaderComponent extends Component {
	PHONE_NUMBER = 'phone_number';

	@reads('args.support') support;

	@service intl;

	get headerLink(){
		return this.args.headerLinks?.firstObject;
	}

	get canShowTitle() {
		return !this.args.companyLogoUrl || this.args.showTitle;
	}

	get supportList() {
		const supportOptionsOrder = ['portal_url', 'report_problem_url', 'phone_number'];
		return supportOptionsOrder.reduce((acc, key) => {
			if(this.support[key]) {
				acc.push({
					key,
					label: key === this.PHONE_NUMBER ? this.support[key] : this.intl.t(`fs.status_page.preview.support_links.${key}`, {
						locale : 'en'
					})
				});
			}
			return acc;
		}, []);
	}
}
