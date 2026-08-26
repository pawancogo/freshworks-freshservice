import optionsComponent from 'ember-power-select/components/power-select/options';
import { computed } from '@ember/object';

export default optionsComponent.extend({
	/**
	 * When options are searched, we sort it by agents first & requesters last.
	 * In the first requester & first agent, we add a custom tag
	 * In rendering the list, above the first agent & requester, we show a section-heading
	 */
	optionsSortedByAgent: computed('options.[]', function () {
		const options = this.options || [];
		options.sort((a, b) => b.helpdesk_agent - a.helpdesk_agent);

		const firstAgent = options.find((user) => user.helpdesk_agent === true);
		const firstRequester = options.find((user) => user.helpdesk_agent === false);
		firstAgent && (firstAgent.firstAgent = true);
		firstRequester && (firstRequester.firstRequester = true);

		return options;
	})
});
