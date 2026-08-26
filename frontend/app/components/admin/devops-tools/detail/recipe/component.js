import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { HELP_VIDEOS } from 'freshservice/constants/devops';

export default class AdminDevopsRecipeDetailComponent extends Component {
    @tracked appDetails = {};
    @tracked srcElement;

    @service fetch;
    @service router;
    @service flashMessages;
    @service intl;
    @service currentAccount;

    installedApplicationId = this.currentRoute.parent.params?.id;
    recipeId = this.currentRoute.attributes?.recipe_id;
    helpVideos = HELP_VIDEOS.recipe;

    constructor() {
        super(...arguments);
        this.loadListData.perform();
        this.getWorketoUrl.perform();
    }

    get breadcrumbs() {
		return  [
			{
			  title: this.intl.t("fs.devops.admin_header_title"),
			  testId: 'admin-devops-title',
			  linkToPjax: {
				transitionTo: {
				  name: "admin.devops_tools",
				},
			  },
			},
			{
				title: this.appDetails.label,
				testId: 'app-details-label'
			}
		];
	}

    get currentRoute() {
        return this.router.currentRoute;
    }

    get showLoader() {
        return this.getWorketoUrl.isRunning;
    }

    @(task(function*() {
        yield this.fetch.request(`devops-platform/applications/installed?installed_application_id=${this.installedApplicationId}`).then((installedApplication) => {
            this.appDetails = installedApplication[0];
        }).catch((err) => {
            let errorCode = err?.errors?.[0].code;
            this.flashMessages.danger(this.intl.t(errorCode ?  `fs.devops.exceptions.${errorCode}`: 'fs.errors.something_went_wrong'));
        });
    }).drop()) loadListData;

    @(task(function*() {
        yield this.fetch.request(`devops-platform/recipes/${this.recipeId}/edit?installed_application_id=${this.installedApplicationId}`).then(res => {
            this.srcElement = res.edit_url;
        }).catch((err) => {
            let errorCode = err?.errors?.[0].code;
            this.flashMessages.danger(this.intl.t(errorCode ?  `fs.devops.exceptions.${errorCode}`: 'fs.errors.something_went_wrong'));
        });
    }).drop()) getWorketoUrl;

    @action
    backButton() {
        this.router.transitionTo('admin.devops_tools.show.recipe', { id: this.installedApplicationId });
    }
}