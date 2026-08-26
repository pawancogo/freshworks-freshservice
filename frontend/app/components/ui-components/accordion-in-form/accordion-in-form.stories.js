import { hbs } from 'ember-cli-htmlbars';
import EmberObject from '@ember/object';

export default {
  title: 'ui-components/accordion-in-form',
  component: 'UiComponentsAccordionInForm',
  parameters: {
    docs: {
      description: {
        component: "The AccordionInForm component is used to display a collapsible accordion within a form. It supports validation and error display, and is customizable through various properties such as model, schema, and field options."
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded}}

          <div class="ember-form">
            <UiComponents::AccordionInForm
              @model={{this.model}}
              @propertyName={{this.propertyName}}
              @formScope={{this.formScope}}
              @schema={{this.schema}}
            >
              <form>
                <div class="form-field">
                  <label for="name">Name</label>
                  <input type="text" id="name" class="form-control" placeholder="Enter your name">
                </div>
                <div class="form-field">
                  <label for="email">Email</label>
                  <input type="email" id="email" class="form-control" placeholder="Enter your email">
                </div>
                <div class="form-field">
                  <label for="message">Message</label>
                  <textarea id="message" class="form-control" rows="3" placeholder="Enter your message"></textarea>
                </div>
                <button type="button" class="btn btn-primary">Submit</button>
              </form>
            </UiComponents::AccordionInForm>
          </div>
        {{/if}}
      `,

      context: {
        ...args,
        loadTranslations: loadTranslations()
      },
    };
  },

  name: 'Default',

  argTypes: {
    model: {
      type: 'object',
      description: 'The model object that contains the data for the form.',
      control: false
    },
    propertyName: {
      type: 'string',
      description: 'The name of the property to be displayed in the accordion header.',
      control: false
    },
    formScope: {
      type: 'object',
      description: 'An object that contains form-related properties, such as showErrorMessage.',
      control: false
    },
    schema: {
      type: 'object',
      description: 'The schema object that defines the structure and validation of the form fields.',
    },
  },

  args: {
    model: EmberObject.create({}),
    formScope: EmberObject.create({
      showErrorMessage: false,
    }),
    schema: EmberObject.create({
      label: 'Sample Accordion Form',
      fieldOptions: {
        expandOnInit: false,
        subTitle: 'This is an accordion form'
      },
    }),
  },
};