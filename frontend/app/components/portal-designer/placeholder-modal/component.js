import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class PortalDesignerPlaceholderModalComponent extends Component {
    @service('portal-designer-translations') portalDesignerTranslations;

    @action
    onPlaceholderClick(event){
        this.args.toggleModal();
        this.portalDesignerTranslations.addPlaceholder(event.target.dataset.placeholder)
    }

    @action
    onCloseModal(){
        if(this.portalDesignerTranslations.currentFroalaEditor){ //focussing the editor after closing the modal
            this.portalDesignerTranslations.currentFroalaEditor.$el.focus();
        }
        this.args.toggleModal();
    }
}
