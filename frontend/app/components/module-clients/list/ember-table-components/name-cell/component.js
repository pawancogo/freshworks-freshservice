import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class ModuleClientsListEmberTableClientsNameCellComponent extends Component {

    isEllipsisActive(e) {
        return e?.offsetWidth < e?.scrollWidth;
    }

    @action
    handleOnShowCallback(instance) {
        let ellipsisElement = instance.reference.querySelector('[data-ellipsis="true"]');
        return !!ellipsisElement && this.isEllipsisActive(ellipsisElement);
    }
}
