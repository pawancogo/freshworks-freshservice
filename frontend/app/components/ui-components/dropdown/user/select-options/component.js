import optionsComponent from 'ember-power-select/components/power-select/options';
import { set } from '@ember/object';

export default optionsComponent.extend({
	customOptions: null,
	didReceiveAttrs() {
		this._super(...arguments);
		const filteredOptions = this.options.filter(option => !option.deleted && !this.agentIds.includes(option.id));
		set(this, 'customOptions', filteredOptions);
	}
});
