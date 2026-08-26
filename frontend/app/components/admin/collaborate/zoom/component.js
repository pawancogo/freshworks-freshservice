import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class AdminCollaborateZoomComponent extends Component {
    @service intl;

    get breadcrumbs() {
		return  [
			{
			  title: this.intl.t("fs.collaborate.title"),
			  testId: 'collaborate-title',
			  linkToPjax: {
				transitionTo: {
				  name: "admin.collaborate",
				},
			  },
			},
			{
				title: this.intl.t("fs.collaborate.zoom.zoom"),
				testId: "zoom-details-id"
			}
		];
	}
}