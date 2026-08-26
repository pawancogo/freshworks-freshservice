import { hbs } from 'ember-cli-htmlbars';

export default {
	title: 'app-components/avatar-name-card',
	component: 'AppComponentsAvatarNameCard',
	parameters: {
		docs: {
			description: {
				component: 'Extended avatar-user, with name & email next to it'
			}
		}
	}
};

export const Default = {
	render: (args) => {
		return {
			template: hbs`
        <AppComponents::AvatarNameCard
          @name="{{this.name}}"
				  @email="{{this.email}}"
				  @avatarUrl="{{this.avatarUrl}}"
        />
      `,
			context: {
				name: args.name,
				email: args.email,
				avatarUrl: args.avatarUrl
			},
			name: 'Orange, thin',
			argTypes: {
				name: {
					type: 'string',
					description: 'Name to show next to user image'
				},
				email: {
					type: 'string',
					description: 'Email to show next to user image'
				},
				avatarUrl: {
					type: 'string',
					description:
						"Url to fetch user's image from. Defaults to avatarUrl custom circle with first letter of name"
				}
			},

			args: {
				name: 'Name',
				email: 'email@email.com',
				avatarUrl: '/public/images/itil/venkat.jpg'
			}
		};
	}
};
