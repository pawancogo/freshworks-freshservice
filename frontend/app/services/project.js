import ArrayProxy from '@ember/array/proxy';
import translatePaths from 'freshservice/utils/translate-path-value';

import { A } from '@ember/array';
import Service, { inject as service } from '@ember/service';
import { conditionalLogger } from 'freshservice/utils/common';
import { URLS, PREBUILT_TEMPLATES } from 'freshservice/constants/app-components/project';

export default class ProjectService extends Service {
	@service intl;
	@service fetch;
	@service currentAccount;
	@service currentUser;
	_prebuiltTemplates  = PREBUILT_TEMPLATES;

	get projectAdminRouteHeaders() {
		return {
			'/admin/project-management/admin-settings/project-form': this.intl.t('freshrelease.project_fields'),
			'/admin/project-management/admin-settings/integrations': this.intl.t('freshrelease.devops_integrations'),
			'/admin/project-management/admin-settings/integrations/gitlab': this.intl.t('freshrelease.devops_integrations'),
			'/admin/project-management/admin-settings/integrations/github': this.intl.t('freshrelease.devops_integrations'),
			'/admin/project-management/admin-settings/jira-import': this.intl.t('freshrelease.jira_import')
		}
	}

	get allPrebuiltTemplates() {
		let allTemplates = A([]);
		Object.keys(this._prebuiltTemplates).forEach((templateGroupName) => {
			allTemplates.pushObjects(this._prebuiltTemplates[templateGroupName]);
		});
		return allTemplates;
	}

	get hasProjectCreationAccess() {
		return this.currentAccount.hasFeature('fr_project') && (this.currentUser.hasAbilities(['manage_all_projects', 'manage_own_projects']));
	}

	/** List of valid project managemnt admin setting routes in bundle account
	 * For the essentials plans integrations(dev-ops) page is not allowed to access
	 */
	get frAdminSettingRoutes() {
		// NOTE: Remove this comment once essentials plan is merged
		let isEsmCloudEnabled = this.currentAccount.isEsmCloudType;
		return {
			'admin-settings/project-form': { canAccess: true },
			'admin-settings/jira-import': { canAccess: true },
			'admin-settings/integrations': { canAccess: !isEsmCloudEnabled },
			'admin-settings/integrations/github': { canAccess: !isEsmCloudEnabled },
			'admin-settings/integrations/gitlab': { canAccess: !isEsmCloudEnabled }
		};
	}

	get isFrV2IntegrationEnabled() {
		//if fr_app and freshrelease feature exists without fr_project feature then its freshrelease v2
		// if fr_app and fr_project feature exists the its new gen pm
		let frAppInstalled =  this.currentAccount.installedApps?.freshrelease;
		return frAppInstalled && (this.currentAccount.hasFeature('freshrelease') && !this.currentAccount.hasFeature('fr_project'));
	}

	get isNewGenPMEnabled() {
		let frAppInstalled =  this.currentAccount.installedApps?.freshrelease;
		return frAppInstalled && this.currentAccount.hasFeature('fr_project')
	}

	get freshreleaseDomain() {
		// if native intergration enabled, url must be computed with freshlrelease domain, otherwise from freshservice boot route;
		return this.isFrV2IntegrationEnabled ? `${window.location.protocol}//${this.currentAccount.installedApps?.freshrelease.domain}`: '/a/project_management';
	}

	get associationPermission() {
		let roleRequireToShowInDropdownOption =['work_on_projects', 'manage_own_projects', 'manage_all_projects'];
		let roleRequireToCreateProject = ['manage_own_projects', 'manage_all_projects'];
		let roleRquiredToRemoveAssocation = ['work_on_projects', 'manage_all_projects'];

		if(this.isFrV2IntegrationEnabled) {
			// this is only for FR native(v2) integration
			roleRquiredToRemoveAssocation.push('manage_own_projects');
		}


		return  {
			canAssociateProject:  this.isFrV2IntegrationEnabled ||  (this.isNewGenPMEnabled && this.currentUser.hasAbilities(roleRequireToShowInDropdownOption)),
			canCreateProject: this.isFrV2IntegrationEnabled ||  (this.isNewGenPMEnabled && this.currentUser.hasAbilities(roleRequireToCreateProject)),
			canRemoveAssocations: this.currentUser.hasAbilities(roleRquiredToRemoveAssocation)
		}
	}

	constructor() {
		super(...arguments);
		translatePaths(this._prebuiltTemplates, this.intl);
	}

	async fetchCustomTemplates(modelName, infinityModelOptions) {
		let scope = (this.currentAccount.isEsmCloudType || this.currentUser.isBusinessAgent) ? 'business_templates' : 'templates';

		let templateListURL = `${URLS.templateList}?scope=${scope}&page=${infinityModelOptions.page}&per_page=${infinityModelOptions.per_page}`;

		let response = await this.fetch.request(templateListURL, { method: 'GET' });
		return ArrayProxy.create({
			content: response.projects,
			meta: response.meta
		})
	}

	/**
	 * Method to find the project template.
	 * This is will first try to find the template in PREBUILT_TEMPLATES constants, if not found
	 * it will try to fetch the custom template from api
	 * @param {*} id
	 * @returns
	 */
	async findTemplateById(id) {
		let template = this._findInPrebuiltTemplate(id);
		if(template) {
			return Promise.resolve({
				template,
				isCustomTemplate: false
			});
		}	else {
			return this._findInCustomTemplate(id);
		}
	}

	_findInPrebuiltTemplate(id) {
		return this.allPrebuiltTemplates.findBy('id', id);
	}

	async _findInCustomTemplate(id) {
		try {
			let response = await this.fetch.request(`${URLS.fetchProject}?placeholder[id]=${id}`);
			let { project } = response.body;
			if(project.template_flag) {
				return {
					template: response.body.project,
					isCustomTemplate: true
				};
			}else {
				// if selected template id is not template
				return null;
			}

		} catch(err) {
			conditionalLogger.log(`Unable to find the project template of id: ${id}`);
			return null;
		}
	}

	/**
	 * To check if path is a valid project management admin setting routes and user can access this routes
	 * @param {*} path : current url path user try to access
	 * @returns boolean
	 */
	isValidAdminSettingRoute(path) {
		let frPath = this.frAdminSettingRoutes[path];
		return frPath && frPath.canAccess;
	}
}
