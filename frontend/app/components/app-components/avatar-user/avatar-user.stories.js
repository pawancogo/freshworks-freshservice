import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'app-components/avatar-user',
  component: 'AppComponentsAvatarUser',
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
              {{#if this.translationsLoaded}}
                <AppComponents::AvatarUser
                  @size={{this.size}}
                  @isCircle={{this.isCircle}}
                  @isTwoLetter={{this.isTwoLetter}}
                  @name={{this.name}}
                  @user={{this.user}}
                  @imageUrl={{this.imageUrl}}
                  @colorCount={{this.colorCount}}
                  @avatarClass={{this.avatarClass}}
                  @addPlaceholder={{this.addPlaceholder}}
                />
              {{/if}}
              `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
      },
    };
  },

  name: 'Default',

  argTypes: {
    size: {
      type: 'select',

      options: ['xsmall', 'small'],
      description:
        'Applies the class avatar__icon--${this.size}, You can create custom class of this type and pass ' +
        "it as an argument. For example if you have defined a class avatar__icon--big, pass the size= 'big'",
    },

    isCircle: {
      type: 'boolean',

      description: 'Set this to false to make the avatar square',
    },

    alternativeMode: {
      type: 'boolean',

      description: 'Warning: Not an component arg, donot pass this',
      defaultValue: false,

      table: {
        category: 'Display User Metadata',
      },
    },

    isTwoLetter: {
      type: 'boolean',

      description:
        'Set this to true to show the first letters of a two word name',

      table: {
        category: 'Display User Metadata',
      },

      if: {
        arg: 'alternativeMode',
      },
    },

    name: {
      type: 'string',

      description:
        'Denotes the name of avatar, used to generate the short-form name in letter mode ' +
        'or used as alt text when profile photo is shown',

      table: {
        category: 'Display User Metadata',
      },
    },

    user: {
      type: 'object',

      description:
        "User object, which contains ID. The ID can be used by avatar service to fetch avatars when imageUrl hasn't been specified",
    },

    imageUrl: {
      type: 'string',

      description: 'URL to the profile image',

      if: {
        arg: 'alternativeMode',
        truthy: false,
      },

      table: {
        category: 'Display User Metadata',
      },
    },

    colorCount: {
      type: 'number',

      description:
        'Used in conjunction with avatarClass. Pass the number of possible avatarClasses.',
    },

    avatarClass: {
      type: 'string',

      description:
        'Custom avatar class, it is of the form avatarClass+colorCode. Note: colorCode depends on name and passed colorCount',

      table: {
        category: 'Display User Metadata',
      },

      if: {
        arg: 'alternativeMode',
      },
    },

    onAvatarUrlRefetch: {
      description: 'callback function when img fails to load',
    },

    addPlaceholder: {
      type: 'boolean',

      description:
        'Shows a placeholder image when set to true. Overrides other properties.',
    },
  },

  args: {
    size: 'small',
    isCircle: true,
    isTwoLetter: true,
    name: 'Hydro Carbon',
    imageUrl: '/a/assets/images/venkat.jpg',

    user: {
      id: 1,
    },

    colorCount: 3,
    avatarClass: 'my-avatar',
    onAvatarUrlRefetch: () => {},
    addPlaceholder: false,
  },
};
