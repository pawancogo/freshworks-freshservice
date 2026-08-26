import { hbs } from "ember-cli-htmlbars";

export default {
  title: "app-components/email-list",
  component: "AppComponentsEmailList",
  parameters: {
    docs: {
      description: {
        component: 'This story is an example of showing emails list'
      }
    }
  }
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
        <AppComponents::EmailList
            @emailList={{this.emailList}}
            @customClass={{this.customClass}}
            @label={{this.label}}
            @renderEmailsWithoutLabel={{this.renderEmailsWithoutLabel}}
        />
        `,

      context: {
        ...args,
      },
    };
  },

  name: "Default",

  argTypes: {
    emailList: {
      description: "List of emails to display",

      type: {
        name: "array",
      },
    },

    customClass: {
      description: "Custom CSS class for the component",

      type: {
        name: "string",
      },
    },

    label: {
      description: "Label for the email list",

      type: {
        name: "string",
      },
    },

    renderEmailsWithoutLabel: {
      description: "Flag to render emails without a label",

      type: {
        name: "boolean",
      },
    },
  },

  args: {
    emailList: ["example1@example.com", "example2@example.com"],
    customClass: "custom-class",
    label: "Emails",
    renderEmailsWithoutLabel: true,
  },
};
