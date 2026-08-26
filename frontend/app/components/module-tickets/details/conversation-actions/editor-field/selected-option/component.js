import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class EditorFieldSelectedOptionComponent extends Component {

    @action
	optionAdded(element) {
        if(!this.args.option.isValid) {
            element.parentElement.classList.add('ember-power-select-multiple-option-error');
        }
	}

}
