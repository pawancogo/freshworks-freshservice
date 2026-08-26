import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class PortalDesignerSidebarEditTextSettingsComponent extends Component {
    @service('portal-designer-translations') portalDesignerTranslations

		sanitizeConfig = {"ALLOWED_TAGS": []};
    primaryLangCode = this.portalDesignerTranslations.primaryLanguage.id;
    primaryLangText = this.portalDesignerTranslations.primaryLanguage.value;
    @tracked isModalOpen = false;

    @action
		toggleCustomTranslationsModal(){
			this.isModalOpen = !this.isModalOpen;
		}
}
