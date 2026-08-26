import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class UiComponentsMultitabPaneComponent extends Component {
    @tracked isSelected = false;
    @tracked isContentLoaded = false;
    @tracked isLoadedInBackground = false;
    setPaneReference = this.args.setPaneReference;
    contextFor = this.args.contextFor;
    paneId = this.contextFor;
    reloadContent = this.args.reloadContent;// reloads the tab content everytime when the tab is selected

    @action
    registerWithTabNav() {
        this.setPaneReference(this);
    }

    @action
    toggleIsSelected() {
        if(!this.isContentLoaded || this.reloadContent) {
            this.isContentLoaded = !this.isContentLoaded;
        }
        this.isSelected = !this.isSelected;
				this.isLoadedInBackground = false;
    }
}
