import { hbs } from 'ember-cli-htmlbars';

export default {
	title: 'app-components/freddy/translate/full-page-badge/settings',
	component: 'FreddyTranslateBadgeSettingsComponent',
};

export const Default = {
	render: () => {
		return {
			template: hbs`
			<AppComponents::Freddy::Translate::FullPageBadge::Settings/>
`,
		};
	},

	name: 'Default',
};
