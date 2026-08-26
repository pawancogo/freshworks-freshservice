import { hbs } from 'ember-cli-htmlbars';

export default {
	title: 'ui-components/side-nav',
	component: 'UiComponents::SideNav',
	parameters: {
		docs: {
			description: {
				component: 'The component that can be used for side nav requirements',
			},
		},
	},
};

export const Default = {
	render: (args) => {
		return {
			template: hbs`
                <div class='side-nav'>
                    <UiComponents::SideNav
                        @defaultTab = 'workload_levels'
                        @sectionClass = 'workload-admin-section'
                        @scrollToSection = {{true}} as |sideNav|>
                        <sideNav.navHeader>
                            <span class='nav-text'>Overview</span>
                        </sideNav.navHeader>
                        <sideNav.navItem
                            data-test-id = 'workload_levels'
                            @navMapping = {{hash name = 'workload_levels' }}
                            @activateAll = {{this.activateAll}}>
                            <span class='nav-text'>Workload Levels</span>
                        </sideNav.navItem>
                        <sideNav.navItem
                            data-test-id = 'roles_permissions'
                            @navMapping = {{hash name = 'roles_permissions' }}
                            @activateAll = {{this.activateAll}}>
                            <span class='nav-text'>Roles and permissions</span>
                        </sideNav.navItem>
                        <sideNav.navItem
                            data-test-id = 'autofill_dates'
                            @navMapping = {{hash name = 'autofill_dates' }}
                            @activateAll = {{this.activateAll}}>
                            <span class='nav-text'>Autofill planning dates</span>
                        </sideNav.navItem>
                    </UiComponents::SideNav>
                </div>
`,

			context: {
				...args,
			},
		};
	},

	name: 'Default',

	argTypes: {
		defaultTab: {
			description:
				'The first tab that will be selected, ideally the first tab from the tab mapping.',

			type: {
				name: 'string',
				required: true,
			},
		},

		scrollToSection: {
			description:
				'A boolean argument when set to true will scroll to the content section.',

			type: 'boolean',
		},

		sectionClass: {
			description:
				'Any custom class can be passed to override the default styles',

			type: {
				name: 'string',
				required: false,
			},
		},

		navMapping: {
			description:
				'A mapping hash based on which the the side nav will be displayed `{title:I18nised string (Roles and permissions), name: workload_levels, class:border-color--4}`',

			type: {
				name: 'string',
				required: true,
			},
		},

		activateAll: {
			description:
				'A boolean argument when set to true will set all tabs to active.',

			type: 'boolean',
		},

		name: {
			description:
				'Name provided to the navConent to identify the nav item mapping',

			type: {
				name: 'string',
				required: true,
			},
		},
	},

	args: {
		defaultTab: 'workload_levels',
		scrollToSection: true,
		sectionClass: 'ht--20',
	},
};

export const ActivateAll = {
	render: (args) => {
		return {
			template: hbs`
                                <div class='side-nav'>
                                        <UiComponents::SideNav
                                    @defaultTab = 'workload_levels'
                                    @sectionClass = 'workload-admin-section'
                                    @scrollToSection = {{this.scrollToSection}}
                                                @activateAll = {{this.activateAll}}
                                as |sideNav|>
                                                <sideNav.navHeader>
                                    <span class='nav-text'>Overview</span>
                                    </sideNav.navHeader>
                                                <sideNav.navItem
                                    data-test-id = 'workload_levels'
                                    @navMapping	=	{{hash
                                                                name = 'workload_levels'
                                                        }}
                                >
                                    <span class='nav-text'>Workload Levels</span>
                                </sideNav.navItem>
                                                <sideNav.navItem
                                    data-test-id = 'roles_permissions'
                                    @navMapping	=	{{hash
                                                                name = 'roles_permissions'
                                                        }}
                                >
                                    <span class='nav-text'>Roles and permissions</span>
                                </sideNav.navItem>
                                                <sideNav.navItem
                                    data-test-id = 'autofill_dates'
                                    @navMapping	=	{{hash
                                                                name = 'autofill_dates'
                                                        }}
                                >
                                    <span class='nav-text'>Autofill planning dates</span>
                                </sideNav.navItem>
                                        </UiComponents::SideNav>
                                </div>
                        `,

			context: {
				...args,
			},
		};
	},

	name: 'Activate All',

	args: {
		defaultTab: 'workload_levels',
		scrollToSection: true,
		activateAll: true,
		sectionClass: 'ht--20',
	},
};

export const SideNavWithContent = {
	render: (args) => {
		return {
			template: hbs`
                                <div class='side-nav'>
                                        <UiComponents::SideNav
                                    @defaultTab = 'workload_levels'
                                    @sectionClass = 'workload-admin-section'
                                    @scrollToSection = {{this.scrollToSection}}
                                                @activateAll = {{this.activateAll}}
                                as |sideNav|>
                                                <sideNav.navHeader>
                                    <span class='nav-text'>Overview</span>
                                    </sideNav.navHeader>
                                                <sideNav.navItem
                                    data-test-id = 'workload_levels'
                                    @navMapping	=	{{hash
                                                                name = 'workload_levels'
                                                        }}
                                >
                                    <span class='nav-text'>Workload Levels</span>
                                </sideNav.navItem>
                                                <sideNav.navItem
                                    data-test-id = 'roles_permissions'
                                    @navMapping	=	{{hash
                                                                name = 'roles_permissions'
                                                        }}
                                >
                                    <span class='nav-text'>Roles and permissions</span>
                                </sideNav.navItem>
                                                <sideNav.navItem
                                    data-test-id = 'autofill_dates'
                                    @navMapping	=	{{hash
                                                                name = 'autofill_dates'
                                                        }}
                                >
                                    <span class='nav-text'>Autofill planning dates</span>
                                </sideNav.navItem>
                                                <sideNav.navContent @name='workload_levels'>
                                                        <UiComponents::Card as |card|>
                                    <card.content>
                                                                        <section class='allocation-box'>Workload levels</section>
                                                                </card.content>
                                                        </UiComponents::Card>
                                                </sideNav.navContent>
                                                <sideNav.navContent @name='roles_permissions'>
                                                        <UiComponents::Card as |card|>
                                    <card.content>
                                                                        <section class='allocation-box'>Roles and permissions</section>
                                                                </card.content>
                                                        </UiComponents::Card>
                                                </sideNav.navContent>
                                                <sideNav.navContent @name='autofill_dates'>
                                                        <UiComponents::Card as |card|>
                                    <card.content>
                                                                        <section class='allocation-box'>Autofill planning dates</section>
                                                                </card.content>
                                                        </UiComponents::Card>
                                                </sideNav.navContent>
                                        </UiComponents::SideNav>
                                </div>
                        `,

			context: {
				...args,
			},
		};
	},

	name: 'Side nav with content',

	args: {
		defaultTab: 'workload_levels',
		scrollToSection: true,
		activateAll: false,
		sectionClass: 'ht--20',
	},
};
