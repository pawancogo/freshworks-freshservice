import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class PortalDesignerSidebarEditTextPropertiesComponent extends Component {

	@service store;
	@service('portal-designer-translations') portalDesignerTranslations

	constructor(){
		super(...arguments);
		this.portalDesignerTranslations.setFroalaCommandAfter(this.froalaCommandsAfterCallback());
	}

	froalaCommandsAfterCallback(){
		let self=this; //Need access to both editor and component context, so storing component context in "self"
		return function(command){
			if(command==="placeholder_modal"){
				self.portalDesignerTranslations.setCurrentFroalaEditor(this); //Accessing "self" through closure
				self.portalDesignerTranslations.setPlaceholderForPortal(false);
				self.args.togglePlaceholderModal();
				this.$el.blur();
			}
		}
	}
}
