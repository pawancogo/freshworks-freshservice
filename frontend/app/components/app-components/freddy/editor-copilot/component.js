import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { getFreddyLanguages } from 'freshservice/utils/freddy-supported-languages';
import { FREDDY_EDITOR_OPTIONS } from 'freshservice/constants/app-components/freddy/editor-copilot';
export default class FreddyEditorCopilot extends Component {
	@service currentUser;
	@service currentAccount;

	@tracked copilotInProgress = false;
	@tracked supportedLangs = getFreddyLanguages(
		this.currentUser,
		this.currentAccount
	);
	@tracked selectedLang = this.supportedLangs.find(
		(lang) => lang.code === this.currentUser.language
	) || this.supportedLangs.find(
		(lang) => lang.code === 'en'
	);

	get disableOptions() {
		let isEditorHasNoContent = (this.args.editorValue || '').length === 0;
		return isEditorHasNoContent || this.copilotInProgress || this.args.disabled;
	}

	get coPilotOptions() {
		let optionKeys = this.args.coPilotOptions,
			coPilotOptions = [];
		optionKeys.forEach((key) => {
			let option = FREDDY_EDITOR_OPTIONS[key];
			if (
				this.currentAccount[option.feature] &&
				(this.currentUser.hasAbility(option.privilege, this.args.workspaceId) ||
					this.currentAccount[option.addonFeature])
			) {
				coPilotOptions.push(option);
			}
		});
		return coPilotOptions;
	}

	@action
	handleLangChange(language) {
		this.selectedLang = language;
	}

	@action
	setCopilotInProgress(copilotInProgress) {
		this.copilotInProgress = copilotInProgress;
	}

	@action
	setEditorCopilotFormFieldClassInEditor() {
		this.args.setHasEditorCopilot?.(true);
	}
}
