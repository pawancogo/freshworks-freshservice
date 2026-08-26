import { hbs } from 'ember-cli-htmlbars';

export default {
    component: 'AppComponentsUiComponentsAttachmentHint',
    parameters: {
        docs: {
            description: {
                component: 'Displays attachment hint with allowed file types and handles truncation for long lists.'
            }
        }
    },
     argTypes: {
        hint: {
            description: 'Array of allowed file types',
            type: {
                name: "array",
            },
        }
    }
}

export const Default = {
  name: 'Multiple types',
  args: {
    hint: ['.pdf', '.jpg', '.png', '.docx', '.xlsx', '.pptx', '.txt', '.csv']
  },
  render: (args, { globals: { loadTranslations } }) => ({
    template: hbs`<UiComponents::AttachmentHint @hint={{this.hint}} />`,
    context: { ...args, loadTranslations: loadTranslations() }
  })
};

export const SingleType = {
  name: 'Single type',
  args: {
    hint: ['.pdf']
  },
  render: (args, { globals: { loadTranslations } }) => ({
    template: hbs`<UiComponents::AttachmentHint @hint={{this.hint}} />`,
    context: { ...args, loadTranslations: loadTranslations() }
  })
};

export const LongTypeNames = {
  name: 'Long type names (truncated)',
  args: {
    hint: ['.VeryLongTypeNameThatShouldBeTruncated', '.AnotherExcessivelyLongTypeName', '.png', '.jpg', '.docx']
  },
  render: (args, { globals: { loadTranslations } }) => ({
    template: hbs`<UiComponents::AttachmentHint @hint={{this.hint}} />`,
    context: { ...args, loadTranslations: loadTranslations() }
  })
};
