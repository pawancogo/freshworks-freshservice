import { hbs } from 'ember-cli-htmlbars';
import { getOwner } from "@ember/application";
import { on } from "@ember/object/evented";
import EmberObject from '@ember/object';

export default {
  title: 'app-components/file-preview',
  component: 'AppComponentsFilePreview',
  parameters: {
    docs: {
      description: {
        component: "The FilePreview component is used to display a preview of a file attachment. It supports image and PDF file types, providing a visual representation of the file. For unsupported file types, it displays a placeholder message."
      }
    },
  }
};

// Mocking store service for attachment model
const mockStore = () => {
  return on('init', async function () {
    const context = getOwner(this);
    const store = context.lookup('service:store');
    store.createRecord('attachment', {
      id: 1,
      attachmentUrl: '/a/assets/images/portal-designer/banner-thumbnails/celebration.png',
      contentType: 'image/png',
      name: 'Sample Image'
    });
  });
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
          <AppComponents::FilePreview @attachment={{this.attachment}}>
            <div class="no-preview flex-center">
              <img src="/a/assets/images/empty-states/no-preview.svg" alt="Preview not available">
              <p class="mt16 mb0">Preview not available</p>
            </div>
          </AppComponents::FilePreview>
      `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        mockStore: mockStore()
      },
    };
  },

  name: 'Default',

  argTypes: {
    attachment: {
      type: 'object',
      description: 'The attachment object containing details like URL, content type, and name.',
    },
  },

  args: {
    attachment: EmberObject.create({
      id: 1,
      attachmentUrl: '/a/assets/images/portal-designer/banner-thumbnails/celebration.png',
      contentType: 'image/png',
      name: 'Sample Image'
    }),
  },
};
