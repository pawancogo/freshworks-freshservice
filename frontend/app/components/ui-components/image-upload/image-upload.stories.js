import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
  title: 'ui-components/image-upload',
  component: 'UiComponentsImageUpload',
  parameters: {
    docs: {
      description: {
        component: "The ImageUpload component allows users to upload images with a customizable label and optional upload icon. It handles image uploads via a file input and provides feedback on success or error through the flashMessages service."
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
          <UiComponents::AppToaster/>
          <UiComponents::ImageUpload
            class="btn inline-flex-center"
            @labelText={{this.labelText}}
            @upload-icon={{this.uploadIcon}}
            @onUploadSuccess={{this.onUploadSuccess}}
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
    labelText: {
      type: 'string',
      description: 'The text label displayed next to the upload button.',
    },
    uploadIcon: {
      type: 'boolean',
      description: 'Determines if an upload icon should be displayed.',
    },
    onUploadSuccess: {
      type: 'function',
      description: 'Callback function triggered upon successful image upload.',
    },
  },

  args: {
    labelText: 'Upload your own image',
    uploadIcon: true,
    onUploadSuccess: () => action('Image uploaded successfully')(),
  },
};