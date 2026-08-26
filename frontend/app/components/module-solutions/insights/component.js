import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object'
import { run } from '@ember/runloop';


export default class ModuleSolutionsInsightsComponent extends Component {
    @service currentAccount;
    @service currentUser;
    
    get hasKnowledgeCuesFeature(){
		return this.currentAccount.hasFeature("kbase_insights") && this.currentAccount.hasFeature("kbase_insights_onboard") && this.currentUser.hasAbility('view_manage_knowledge_cues');
    }

    @action
    viewTop() {
        run.later(() => window.scrollTo(0,0), -100);
    }

}