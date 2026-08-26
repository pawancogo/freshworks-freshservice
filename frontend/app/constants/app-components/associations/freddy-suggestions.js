import { ticketShowSuggestions } from 'freshservice/utils/tcpr/freddy-suggestions';

const FREDDY_SUGGESTIONS = {
	ticket: [
		{
			name: 'initiated-changes',
			componentName:
				'app-components/associations/freddy-suggestions/initiated-changes',
			moduleType: 'change_cause',
			canShow: function () {
				const isIncidentOrMajorIncident = this.model && (this.model.isIncident || this.model.isMajorIncident);
				return (
					ticketShowSuggestions.call(this, this.model) &&
					isIncidentOrMajorIncident &&
					this.currentAccount.hasFreddyConfig(
						'initiating_change_suggester_enabled'
					) &&
					this.currentUser.hasScopedAbilities(
						['initiating_change_suggester'],
						this.model
					) && 
					this.currentUser.hasScopedAbilities(
						['view_changes'],
						this.model
					)
				);
			},
		},
	],
};

export { FREDDY_SUGGESTIONS };
