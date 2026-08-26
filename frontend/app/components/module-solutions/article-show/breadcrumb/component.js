import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { inject as service } from "@ember/service";

export default class ArticleShowBreadcrumbsComponent extends Component {
  @service currentAccount;
  @service solutions;
  @service intl;

  @tracked breadcrumbs = [];

  get model() {
    return this.args.model;
  }

	get solutionHomeTrasitionHash() {
		return {
			name: 'solutions.index.all_articles',
			models: 'all_articles',
			options: this.queryParams
		}
	}

	get folderTransitionHash() {
		return {
			name: 'solutions.index.categories.folders',
			models: [this.model.categoryId, this.model.folderId]
		}
	}

	get normalBreadcrumbs() {
		return [
			{
				title: this.model.translatedFolderName,
				testId: 'goto-all-articles-page',
				linkToPjax: {
					transitionTo: this.solutionHomeTrasitionHash
				}
			},
			{
				title: this.intl.t("fs.solutions.alias_name"),
				testId: 'goto-all-articles-page',
				linkToPjax: {
					transitionTo: this.folderTransitionHash
				}
			},
			{
				title: this.model.title,
				testId: 'module-solutions-details-title'
			}
		];
	}

  constructor() {
    super(...arguments);
    this.loadBreadCrumbs();
  }

  async loadBreadCrumbs() {
    const breadcrumbs = await this.solutions.loadBreadCrumbs(this.model, this.queryParams);
    this.breadcrumbs = breadcrumbs;
  }
}
