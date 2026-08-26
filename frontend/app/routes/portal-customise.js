import Route from "@ember/routing/route";
import { DESGINER_DEFAULT_PAGE, COLORS_AND_FONTS } from 'freshservice/constants/portal-designer';
export default class PortalCustomiseIndexRoute extends Route {
	model({portal_id: portalId}){
		return { portalId };
	}

	beforeModel(transition){
		if(transition.targetName==="portal-customise.index"){
			let defaultPage = DESGINER_DEFAULT_PAGE;
			if(!this.currentAccount.hasFeature('home_page_designer')){
				defaultPage = COLORS_AND_FONTS;
			}
			const queryParams = transition.to?.queryParams || {};
			this.transitionTo('portal-customise.designer', defaultPage, { queryParams });
		}
	}
}
