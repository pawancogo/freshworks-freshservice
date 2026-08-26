import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { next } from '@ember/runloop';

export default class FreddyTranslateBadgeWrapperComponent extends Component {

	@tracked isLanguagePanelOpen = false;
	editTriggerElement = null;

	@action
	openLanguagePanel(hoverDropdown, event) {
		// Keep the edit click from bubbling to ticket header handlers while the hover toolbar closes.
		event?.stopPropagation();
		hoverDropdown?.actions?.close();

		this.editTriggerElement = event?.currentTarget ?? null;
		// Open preferences on the next run loop so the hover dropdown can finish closing first.
		next(() => {
			this.isLanguagePanelOpen = true;
		});
	}

	@action
	closeLanguagePanel() {
		this.isLanguagePanelOpen = false;
	}

	@action
	closeLanguagePanelOnTabAction() {
		if (!this.isLanguagePanelOpen) {
			return;
		}

		this.isLanguagePanelOpen = false;
		this.editTriggerElement?.focus?.();
	}

	@action
	onLanguageSelect(lang, dropdown) {
		this.closeLanguagePanel();
		this.args.onLanguageSelect?.(lang, dropdown);
	}
}
