import BasicStepsContainerComponent from 'freshservice/components/module-onboarding/basic-steps-container/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';

export default class MspModuleOnboardingBasicStepsContainerComponent extends BasicStepsContainerComponent {
	@reads('args.complete_recommendation') completeRecommendation;
	@reads('args.data.onboarding.setup_email') isSetupEmailCompleted;
	@tracked showSupportEmailModal = false;

	@action
	toggleSupportEmailModal() {
		this.showSupportEmailModal = !this.showSupportEmailModal;
		if (this.showSupportEmailModal && !this.isSetupEmailCompleted) {
			this.completeRecommendation('setup_email');
		}
	}

}
