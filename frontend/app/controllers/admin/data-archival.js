import Controller from '@ember/controller';
import { inject as service } from '@ember/service';

export default class DataArchivalController extends Controller {
	@service intl;

	get breadcrumbs() {
		return [
			{
				title: this.intl.t("fs.module_admin.data_archival.title"),
				testId: "data-archival-title"
			}
		];
	}
}
