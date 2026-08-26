import radioGroupComponent from 'ember-dynamic-form/components/form-fields/radio-group/component';
import { computed } from '@ember/object';

export default radioGroupComponent.extend({
	selectedIcon: computed('fieldOptions.radioFieldSelectedIcon', function() {
		const radioFieldSelectedIcon = this.fieldOptions?.radioFieldSelectedIcon;
		return radioFieldSelectedIcon ? radioFieldSelectedIcon : 'online';
	}),
});
