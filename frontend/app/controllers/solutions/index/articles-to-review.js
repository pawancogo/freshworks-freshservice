import Controller from '@ember/controller';
import { inject as service } from "@ember/service";

export default class InsightsController extends Controller {
	@service currentAccount;
	@service currentUser;

	get hasKnowledgeCuesFeature(){
		return this.currentAccount.hasFeature("kbase_insights") && this.currentAccount.hasFeature("kbase_insights_onboard") && this.currentUser.hasAbility('view_manage_knowledge_cues');
	}
}

