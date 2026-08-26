import Component from '@ember/component';
import { action } from "@ember/object";
import { inject as service } from '@ember/service';

export default class TrialTerminationComponent extends Component {

		@service trialTermination;

		@action
		showMessage() {
				this.trialTermination.trialToTerminate(this.tryActivatePlan);
				this.terminatingTrial();
		}
}
