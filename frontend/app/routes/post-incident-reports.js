import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { isITWorkspaceType } from 'freshservice/utils/workspace';
import {
	TABLE_CONFIG,
	DEFAULT_QUERY_HASH,
	PIR_VIEW_ID
} from 'freshservice/constants/post-incident-reports/list';

export default class PostIncidentReportsRoute extends Route {
	@service flashMessages;
	@service currentAccount;
	@service currentUser;
	@service workspaces;
	@service intl;
	@service store;
	@service router;
	@service('post-incident-reports') postIncidentReportsService;

	queryParams = {
		page: { refreshModel: true },
		per_page: { refreshModel: true },
		order_by: { refreshModel: true },
		order_type: { refreshModel: true },
		query_hash: { refreshModel: true },
	};

	canAccessPIR() {
		const privilegedWorkspaces = this.currentUser.userData.privileged_workspaces?.['manage_tickets'];
		return this.workspaces.getCurrentUserWorkspaces()?.some(ws => {
			return isITWorkspaceType(ws) && privilegedWorkspaces?.some(wsId => wsId === +ws.id);
		});
	}

	beforeModel(transition) {
		if (!this.canAccessPIR() || !this.currentAccount.hasFeature('major_incident')) {
			transition.abort();
			this.transitionTo('dashboard');
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'))
		}
	}

	createFinalParams(params) {
		const sessionStorageParams =
			this.postIncidentReportsService.pageParamsPref || {};
		const localStorageParams =
			this.postIncidentReportsService.pageParamsPrefFromStorage || {};

		// Create the final parameters object, giving precedence to user params if they are defined
		const finalParams = {
			...TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES,
			...localStorageParams,
			...sessionStorageParams,
		};
		Object.keys(params).forEach((key) => {
			if (params[key] !== undefined && params[key] !== null) {
				finalParams[key] = params[key];
			}
		});
		return finalParams;
	}

	model(params) {
		const payload = {
			data: {
				id: PIR_VIEW_ID,
				type: 'module-view',
				attributes: {
					queryHash: []
				},
			}
		};	
		const moduleViewModelRecord = this.store.push(payload);
		const finalParams = this.createFinalParams(params);

		this.postIncidentReportsService.pageParamsPref = finalParams;
		let queryHash = finalParams.query_hash;
		try {
			moduleViewModelRecord.queryHash =
				typeof queryHash === 'string' && queryHash.trim()
					? JSON.parse(queryHash)
					: DEFAULT_QUERY_HASH;
		} catch (error) {
			console.error('Failed to parse queryHash:', error);
			moduleViewModelRecord.queryHash = {};
		}
		return { modelParams: finalParams, selectedView: moduleViewModelRecord };
	}
}
