import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { PORTAL_HOME_DESIGNER_URL } from 'freshservice/constants/portal-designer';
import { COLORS_AND_FONTS_COMPONENT_NAME } from 'freshservice/constants/portal-designer/fonts';

export default class PreviewFrameComponent extends Component {
	@service('portal-designer-translations') portalDesignerTranslations;
	@service('portal-builder') builder;

	@tracked url;
	@tracked isLoading = true;

	constructor(){
		super(...arguments);
		this.setPageSource();
	}

	showHomePageDesigner(){
		this.url = `${PORTAL_HOME_DESIGNER_URL}&portal_id=${this.args.portalId}&builder=true`;
	}

	showColorsAndFonts(){
		this.url = `${PORTAL_HOME_DESIGNER_URL}&fonts=true&portal_id=${this.args.portalId}`;
		if(this.builder.updateEditorComponentName)
			this.builder.updateEditorComponentName(COLORS_AND_FONTS_COMPONENT_NAME);
	}

	@action
	setPageSource(){
		switch(this.args.page) {
			case 'home-page-designer':
				this.showHomePageDesigner();
				break;
			case 'colors-and-fonts':
				this.showColorsAndFonts();
				break;
			default:
				break;
		}
	}

	@action
	onIframeLoad(event){
		this.isLoading = false;
		event.currentTarget.classList.remove('hide');
	}
}
