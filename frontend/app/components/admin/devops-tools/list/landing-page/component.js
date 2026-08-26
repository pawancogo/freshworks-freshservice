//glimmer components
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

//ember addons
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';

//constants
import { DEVOPS_TOOLS, API_URLS } from 'freshservice/constants/devops';

const RECIPE_MAX_LIMIT = 20;
const CONNECTION_MAX_LIMIT = 10;

export default class AdminDevopsToolsListNewSectionComponent extends Component {
	//services
	@service intl;
	@service devops;
	@service fetch;

	//tracked properties
	@tracked installedApps = [];
	@tracked uninstalledApps = [];

	//local properties
	devopsCountObj = {};

	constructor() {
		super(...arguments);
		this.getApplicationDetails.perform();
	}

	//private methods
	getInstalledAppId(appId) {
		return [...this.devops.devopsApps].find(app => app.id === appId)?.configs?.installed_app_id;
	}

	//actions
	@action
	getConnectionsCount(installedApp) {
		const installedAppId = this.getInstalledAppId(installedApp.id);
		return this.devopsCountObj[installedAppId].connectionsCount;
	}

	@action
	getRecipesCount(installedApp) {
		const installedAppId = this.getInstalledAppId(installedApp.id);
		return this.devopsCountObj[installedAppId].recipesCount;
	}

	@action
	showConnectionsCountDesc(installedApp) {
		const connectionsCount = this.getConnectionsCount(installedApp);
		const connectionKey = connectionsCount === 1 ? 'fs.devops.landing_page.connection_count' : 'fs.devops.landing_page.connections_count';
		return this.intl.t(connectionKey, { count: connectionsCount });
	}

	@action
	showRecipesCountDesc(installedApp) {
		const recipesCount = this.getRecipesCount(installedApp);
		const recipeKey = recipesCount === 1 ? 'fs.devops.landing_page.recipe_count' : 'fs.devops.landing_page.recipes_count';
		return this.intl.t(recipeKey, { count: recipesCount });
	}

	@action
	disableCreateBtn(installedApp, connectionRecipeType) {
		const installedAppId = this.getInstalledAppId(installedApp.id);
		const devopsCountObj = this.devopsCountObj[installedAppId];
		if(connectionRecipeType === DEVOPS_TOOLS.RECIPE) {
			return (devopsCountObj.connectionsCount === 0 || devopsCountObj.recipesCount === RECIPE_MAX_LIMIT);
		} else {
			return this.devopsCountObj[installedAppId].connectionsCount === CONNECTION_MAX_LIMIT;
		}
	}

	@action
	getUrl(installedApp) {
		const installedAppId = this.getInstalledAppId(installedApp.id);
		if(installedAppId) {
			return `devops_tools/${installedAppId}`;
		}
	}

	@task(function* () {
		this.args.devopsApps.forEach(app => {
			if (app.installed) {
				this.installedApps.push(app);
			} else {
				this.uninstalledApps.push(app);
			}
		});

		// Fetching installed app details from devops platform
		let requestPayload = [...this.devops.devopsApps].filter(app =>
			this.installedApps.some((installedApp) => app.id === installedApp.id)
		);

		requestPayload = requestPayload.map(app => app?.configs?.installed_app_id);

		yield this.fetch.request(API_URLS.GET_APPLICATION_DETAILS, {
				method: 'POST',
				body: requestPayload,
			}).then(appDevopsInfo => {
				this.devopsCountObj = appDevopsInfo.reduce((countObj, app) => {
					countObj[app.installed_application_id] = {
						connectionsCount: app.connections_count,
						recipesCount: app.recipes_count,
					};
					return countObj;
				}, {});
			});
	}).drop() getApplicationDetails;

	@action
	getRecipeTooltipText(app) {
		const recipesCount = this.getRecipesCount(app);
		if (recipesCount === RECIPE_MAX_LIMIT) {
			return this.intl.t('fs.devops.reached_max_recipe', { limit: RECIPE_MAX_LIMIT });
		}
		return this.intl.t('fs.devops.create_recipe_empty_connection_tooltip');
	}
}
