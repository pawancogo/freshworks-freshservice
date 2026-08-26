import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { getCustomLookupUnassigned } from 'freshservice/constants/filter-fields-options';

export default class UiComponentsDropdownEmptyOptionComponent extends Component {
    @service intl;
    emptyOption = getCustomLookupUnassigned(this.intl);

    get showEmptyOption() {
        let currentSelection = [];
        //  Show empty option when no results found
        if (this.args.select.isOpen && !this.args.select.results.length) {
            currentSelection = this.args.select.selected;
            let isEmptySelected = currentSelection.some(s => s.id === this.emptyOption.id);
            //  Show empty option only when it's not selected
            return !isEmptySelected;
        }
        return false;
    }

    @action
    emptyOptionClicked() {
        this.args.select.actions.choose(this.emptyOption);
        //  Close dropdown
        this.args.select.actions.close();
    }
}
