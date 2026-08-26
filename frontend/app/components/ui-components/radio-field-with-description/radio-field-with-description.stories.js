import { hbs } from "ember-cli-htmlbars";

export default {
  title: "ui-components/radio-field-with-description",
  component: "UiComponentsRadioFieldWithDescription",
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
            <UiComponents::RadioFieldWithDescription
              @options={{this.options}}
              @model={{this.model}}
              @property={{this.property}}
              @schema={{this.schema}}
              />
            `,

      context: {
        ...args,
      },
    };
  },

  name: "Default",

  argTypes: {
    options: {
      description: "Array of radio options",

      type: {
        name: "array",

        value: {
          label: "string",
          value: "string",
        },
      },
    },

    model: {
      description: "The model object",

      type: {
        name: "object",
      },
    },

    property: {
      description: "The property on the model to update",

      type: {
        name: "string",
      },
    },

    schema: {
      description: "schema object",

      type: {
        name: "object",
      },
    },
  },

  args: {
    options: [
      {
        label: "Male",
        value: "male",
      },
      {
        label: "Female",
        value: "female",
      },
      {
        label: "Other",
        value: "other",
      },
    ],

    model: {
      gender: "male",
    },

    property: "gender",

    schema: {
      fieldOptions: {
        componentPath: "ui-components/radio-field-with-description",

        choices: [
          {
            label: "Male",
            value: "male",
            description: "Male",
          },
          {
            label: "Female",
            value: "female",
            description: "female",
          },
          {
            label: "Other",
            value: "other",
            description: "other",
          },
        ],

        propertyName: "gender",
        labelComponentPath: "ui-components/radio-field-with-description/label",
      },
    },
  },
};
