import Component from "@glimmer/component";
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

// utils
import resizeElement from 'freshservice/utils/resize-element';
import moveElement from 'freshservice/utils/move-element';

export default class ShowParentComponent extends Component {
    @service store;
    @service solutions;

    dragHandleSelector = '.show-parent-header';
    draggableElementSelector = '.show-parent';
    resizableElementsSelector = '.show-parent .resizer';

    @action
    initializeUtils() {
        resizeElement(this.draggableElementSelector, this.resizableElementsSelector);
        moveElement(this.draggableElementSelector, this.dragHandleSelector);
    }
}