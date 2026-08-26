import Component from '@glimmer/component';
import { action } from "@ember/object";

export default class StatusPageServiceSettingsAddGroupsServiceField extends Component {
    @action
    onSelect(dropdown, callbackFn) {
        dropdown.actions.close();
        callbackFn?.();
    }
}