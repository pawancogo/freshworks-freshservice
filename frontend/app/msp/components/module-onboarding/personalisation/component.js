import { action } from '@ember/object';
import { reads } from 'macro-decorators';

import ModuleOnboardingPersonalisationComponent from 'freshservice/components/module-onboarding/personalisation/component';
import extendForMSP, {
	EXTENSION_TYPE,
} from 'freshservice/decorators/extend-for-msp';

const GLOBAL_WORKSPACE_STEPS = [
	'automate_ticket_resolution',
	'create_custom_fields',
];

export default class MspModuleOnboardingPersonalisationComponent extends ModuleOnboardingPersonalisationComponent {
	@extendForMSP(EXTENSION_TYPE.CHILD) showMorePersonalisation = false;
	@reads('data.onboarding.setup_portal') isSetupPortalCompleted;

	@extendForMSP(EXTENSION_TYPE.CHILD)
	@action
	complete_recommendation(step) {
		let param = {
			onboarding: {
				[step]: true,
			},
		};
		this.personalizedOnboarding
			.saveOnboardingProgress(param)
			.then(() => {
				this.updateOnboardingStep(step);
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			});
	}

	updateOnboardingStep(step) {
		this.data = {
			...this.data,
			onboarding: {
				...this.data.onboarding,
				[step]: true,
			},
		};
	}

	@action
	toggleModal() {
		super.toggleModal();
		if (this.showExplorePortalModal && !this.isSetupPortalCompleted) {
			this.complete_recommendation('setup_portal');
		}
	}

	visitFeature(step) {
		let feature = this.personalisation_urls[step];

		if (
			feature &&
			feature.page_type === 'ws_hardrefresh' &&
			GLOBAL_WORKSPACE_STEPS.includes(step)
		) {
			window.open(`/ws/${this.globalWorkspaceId}${feature.url}`, '_self');
		} else {
			super.visitFeature(step);
		}
	}
}
