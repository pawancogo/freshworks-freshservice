import Component from '@glimmer/component';
import { action } from "@ember/object";

export default class AdminDevopsFormComponent extends Component {

	hintConfig = {
		hostName: 'ui-components/form-fields/form-hint'
	}

    @action
    onFieldChange(model, property, value, propertyObj) {
        //need to prepopulate the title and description based on recipe template selection
        if (property === 'recipeTemplateId') {
            let selectedObj = propertyObj?.options?.findBy('id', value);
            model.name = selectedObj ? selectedObj.title : '';
            model.description = selectedObj ? selectedObj.description : '';
        }
    }
}
