import { hbs } from 'ember-cli-htmlbars';

import { action } from '@storybook/addon-actions';
import { FROALA_TOOLBAR_OPTIONS } from '/.storybook/constants/froala-config';

const ARG_TYPES = {
  propertyName: {
    description:
      'The name of the property which is to be associated to the text area',
    control: { disable: true },
  },
  object: {
    description: 'Model object',
    control: { disable: true },
  },
  placeholder: {
    description: 'Placeholder text',
  },
  inputClasses: {
    description: 'Adds specified classes to the textarea input',
  },
  required: {
    description: 'Sets whether the input is mandatory or not',
  },
  disabled: {
    description: 'Sets whether the input is disabled or not',
  },
  labelClasses: {
    description: 'Adds specified classes to the label',
  },
  update: {
    description: 'Update callback for textarea',
    control: { disable: true },
  },
  fieldOptions: {
    description:
      "Field options to be passed to the text area. 'customType' attribute inside fieldOptions is used to enable special textarea fields such as currency field. Froala editor also uses this attribute for configuration (For supported froala configs, please refer https://froala.com/wysiwyg-editor/docs/api/ )",
    control: { disable: true },
  },
  onEditorInsert: {
    description: 'Editor insert callback for froala',
    control: { disable: true },
  },
};

const ARGS = {
  propertyName: 'Description',
  placeholder: 'Please type here',
  inputClasses: 'field-action-inputs',
  labelClasses: 'label',
  required: false,
  disabled: false,
  update: () => action('onUpdate')(),
  onEditorInsert: () => action('onEditorInsert')(),
  fieldOptions: {},
  object: {},
};

export default {
  title: 'form-fields/textarea-field',
  component: 'FormFieldsTextareaField',
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
                <FormFields::TextareaField
                    @propertyName = {{propertyName}}
                    @object = {{object}}
                    @placeholder = {{placeholder}}
                    @inputClasses = {{inputClasses}}
                    @required = {{required}}
                    @disabled = {{disabled}}
                    @labelClasses	= {{labelClasses}}
                    @update = {{fn update}}
                    @onEditorInsert = {{fn onEditorInsert}}
                    @fieldOptions = {{fieldOptions}}/>
                `,

      context: {
        ...args,
      },
    };
  },

  name: 'Default',
  argTypes: ARG_TYPES,
  args: ARGS,
};

export const RichText = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                    <div class='textfield-wrapper {{if this.fieldOptions.richText 'froala-editor'}}'>
                        <FormFields::TextareaField
                            @propertyName   = 'Description'
                            @object         = {}
                            @update         = {{fn update}}
                            @onEditorInsert = {{fn onEditorInsert}}
                            @fieldOptions   = {{fieldOptions}}/>
                    </div>
                `,

      context: {
        ...args,
        loadTranslations: loadTranslations()
      },
    };
  },

  name: 'Rich Text',

  args: {
    fieldOptions: FROALA_TOOLBAR_OPTIONS.fieldOptions,
    update: () => action('onUpdate')(),
    onEditorInsert: () => action('onEditorInsert')(),
  },
};
