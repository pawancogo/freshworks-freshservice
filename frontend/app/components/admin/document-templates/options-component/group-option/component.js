import OptionsComponent from 'ember-power-select/components/power-select/options';
import { computed } from '@ember/object';
import { NATIVE_APP } from 'freshservice/constants/admin/document-templates/esign-settings';

export default OptionsComponent.extend({

	customGroupOptions: computed('options.@each.options', function () {
		return this.options.find(group => group.name === 'custom')?.options || [];
	}),

	customGroupHasEnabledOptions: computed('customGroupOptions.@each.isDisabled', function () {
		return this.customGroupOptions.some(opt => !opt.isDisabled);
	}),

	isNativeEsignSelected: computed('select.selected.id', function () {
		return this.select?.selected?.id == NATIVE_APP.id;
	}),

	shouldShowOptions: computed('isNativeEsignSelected', 'customGroupHasEnabledOptions', function () {
		// If native esign is selected and there are no enabled custom options, hide the dropdown
		return !(this.isNativeEsignSelected && !this.customGroupHasEnabledOptions);
	})

});
