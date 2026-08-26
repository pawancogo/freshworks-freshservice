import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'ui-components/visual-card',
  component: 'UiComponentsVisualCard',
  parameters: {
    docs: {
      description: {
        component: "The VisualCard component is a versatile UI element designed to display key information in a visually appealing card format. It supports customization of background color, additional CSS classes, and tail color. The card can display a subject, count, and an optional description with an icon."
      }
    },
  }
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
        <UiComponents::VisualCard
          @tailColor={{this.tailColor}}
          @bgColor={{this.bgColor}}
          @addlClasses={{this.addlClasses}}
          @boxSubject={{this.boxSubject}}
          @boxCount={{this.boxCount}}
          @boxDescValue={{this.boxDescValue}}
          @boxDescText={{this.boxDescText}}
          @boxDescIcon={{this.boxDescIcon}}
        />
      `,
      context: {
        ...args,
      },
    };
  },

  name: 'Default',

  argTypes: {
    tailColor: {
      type: 'select',
      options: ['blue', 'green'],
      description: 'The color of the tail of the card.',
    },
    bgColor: {
      type: 'select',
      options: ['blue', 'green'],
      description: 'The background color of the card.',
    },
    addlClasses: {
      type: 'string',
      description: 'Additional CSS classes for the card.',
    },
    boxSubject: {
      type: 'string',
      description: 'The subject or title of the card.',
    },
    boxCount: {
      type: 'string',
      description: 'The count or number displayed on the card.',
    },
    boxDescValue: {
      type: 'string',
      description: 'The value of the description displayed on the card.',
    },
    boxDescText: {
      type: 'string',
      description: 'The text of the description displayed on the card.',
    },
    boxDescIcon: {
      type: 'string',
      description: 'The icon used in the description of the card.',
    },
  },

  args: {
    tailColor: 'blue',
    bgColor: 'blue',
    addlClasses: '',
    boxSubject: 'Sample Subject',
    boxCount: '42',
    boxDescValue: '20%',
    boxDescText: 'reduction',
    boxDescIcon: 'arrow-down',
  },
};