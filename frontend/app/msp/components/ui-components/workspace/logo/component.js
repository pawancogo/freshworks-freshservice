import UiComponentsWorkspaceLogoComponent from 'freshservice/components/ui-components/workspace/logo/component';
import { capitalize } from '@ember/string';
import { isPresent } from '@ember/utils';
import hashCode from 'freshservice/utils/hash-code';

const TOTAL_COLORS = 5;
const CHECK_FOR_ALPHABETS = /[a-z]/i;
const NO_PROFILE_PIC = 'noprofilepic';
const NO_CLIENT_PIC = 'noclientpic';

export default class MspUiComponentsWorkspaceLogoComponent extends UiComponentsWorkspaceLogoComponent {
	get logoIcon() {
		if (this.wsPrefix === null) {
			return this.isModernUI ? NO_CLIENT_PIC : NO_PROFILE_PIC;
		}
		return false;
	}

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	get wsPrefix() {
		let initials = this.workspace.get('name')?.trim();

		if (initials) {
			let letters = initials.split(' ').filter((elem) => {
				return isPresent(elem);
			});

			if (letters.length > 1) {
				let first = capitalize(letters.shift()[0]);
				let last = capitalize(letters.shift()[0]);
				initials = first + last;
			} else {
				initials = capitalize(letters.shift()[0]);
			}

			if (CHECK_FOR_ALPHABETS.test(initials)) {
				return initials;
			}
		}
		return null;
	}

	get logoTypeClass() {
		let code = hashCode(this.workspace.get('name') || '');
		return this.canShowTextLogo
			? `ws-logo client--bg--${(code % TOTAL_COLORS) + 1}`
			: `ws-image ${this.logoIcon === NO_CLIENT_PIC ? 'client-blank-img' : ''}`;
	}
}