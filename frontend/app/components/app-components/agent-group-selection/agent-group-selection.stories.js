import { hbs } from 'ember-cli-htmlbars';

export default {
	title: 'app-components/agent-group-selection',
	component: 'AgentGroupSelection',
	parameters: {
		docs: {
			description: {
				component:
					'Component to assign agents to groups. Filters available groups and agents based on workspace and current selection.',
			},
		},
	},
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
                  <AppComponents::AgentGroupSelection
                    @groupLabel             = {{groupLabel}}
                    @agentLabel             = {{agentLabel}}
                    @workspaceId            = {{workspaceId}}
                    @groupId                = {{groupId}}
                    @agentId                = {{agentId}}
                    @onGroupChange          = {{onGroupChange}}
                    @onAgentChange          = {{onAgentChange}}
                    @disableAgentGroups     = {{disableAgentGroups}}
                    @restrictBusinessAgents = {{restrictBusinessAgents}}
                  />
      `,
			context: {
				...args,
				loadTranslations: loadTranslations(),
			},
		};
	},

	name: 'Default',

	argTypes: {
		groupLabel: {
			description: 'Label shown for the group dropdown',
			type: { name: 'string' },
		},
		agentLabel: {
			description: 'Label shown for the agent dropdown',
			type: { name: 'string' },
		},
		groupId: {
			description: 'Currently selected group ID',
			type: { name: 'string' },
		},
		agentId: {
			description: 'Currently selected agent ID',
			type: { name: 'string' },
		},
		selectedWorkspaceId: {
			description: 'ID of the selected workspace',
			type: { name: 'string' },
		},
		disableAgentGroups: {
			description: 'Disable the dropdowns',
			type: { name: 'boolean' },
		},
		onGroupChange: {
			description: 'Handler triggered when group changes',
			type: { name: 'function' },
			table: { disable: true },
		},
		onAgentChange: {
			description: 'Handler triggered when agent changes',
			type: { name: 'function' },
			table: { disable: true },
		},
	},

	args: {
		groupId: '1',
		agentId: '101',
		selectedWorkspaceId: '10',
		groupLabel: 'Select Group',
		agentLabel: 'Select Agent',
		disableAgentGroups: false,
		onGroupChange: (group) => console.log('Group changed:', group),
		onAgentChange: (agent) => console.log('Agent changed:', agent),
	},
};
