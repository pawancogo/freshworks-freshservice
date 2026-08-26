import Controller from '@ember/controller';
import { inject as service } from '@ember/service';

export default class AdminDataUsageController extends Controller {
	@service intl;

	get breadcrumbs() {
		return [
			{
				title: this.intl.t('fs.module_admin.data_usage.title'),
				testId: 'data-usage-title',
			},
		];
	}
}
