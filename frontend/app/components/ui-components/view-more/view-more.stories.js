import { hbs } from 'ember-cli-htmlbars';


export default {
  title: 'ui-components/view-more',
  component: 'UiComponentsViewMore',
  parameters: {
    docs: {
      description: {
        component: 'Component that can be wrapped around content to provide short preview of the content, along with option to expand and collapse it.'
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                {{#if this.translationsLoaded}}
                    <UiComponents::ViewMore
                      @content={{this.content}}
                      @keepContentOpened={{this.keepContentOpened}}
                      @hideViewMore={{this.hideViewMore}}
                      @maxHeight={{this.maxHeight}}
                      @viewMoreText={{this.viewMoreText}}
                      @viewLessText={{this.viewLessText}}
                      @onOpen={{this.onOpen}}
                      @onClose={{this.onClose}}
                      @customClass={{this.customClass}}
                    >
                          {{this.content}}
                    </UiComponents::ViewMore>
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
    content: {
      description:
        'Content that needs to be displayed. Pass this when content is dynamic.',

      type: {
        name: 'string',
        required: false,
      },
    },

    keepContentOpened: {
      description: 'Can be set to true to force expand the content',

      type: 'boolean',
    },

    hideViewMore: {
      description:
        "Can be set to true to hide view more button. Note: Text will be force opened if this is set to true, and custom class won't apply",

      type: 'boolean',
    },

    maxHeight: {
      description:
        'Can be used to set max height (in px) after which content is hidden',

      type: 'number',
    },

    viewMoreText: {
      description: 'Used to set custom view more text',

      type: 'string',
    },

    viewLessText: {
      description: 'Used to set custom view less text',

      type: 'string',
    },

    onOpen: {
      description:
        'Callback triggered when toggled to Open State i.e on view more',

      type: 'event',

      table: {
        disable: true,
      },
    },

    onClose: {
      description:
        'Callback triggered when toggled to Close State i.e on view less',

      type: 'event',

      table: {
        disable: true,
      },
    },

    customClass: {
      description: 'Strings of Classes, used for adding custom styling',

      type: 'string',
    },

    children: {
      description:
        'Child elements can be passed to ViewMore component, can be html or text',
    },
  },

  args: {
    content:
      "This is a random string, please do not read it. There is absolutely no benefit to reading this. Still reading?.. Please don't. You have more productive things to do than read this text. Contrary to popular belief, Lorem Ipsum is not simply random text. It has roots in a piece of classical Latin literature from 45 BC, making it over 2000 years old. Richard McClintock, a Latin professor at Hampden-Sydney College in Virginia, looked up one of the more obscure Latin words, consectetur, from a Lorem Ipsum passage, and going through the cites of the word in classical literature, discovered the undoubtable source. Lorem Ipsum comes from sections 1.10.32 and 1.10.33 of 'de Finibus Bonorum et Malorum' (The Extremes of Good and Evil) by Cicero, written in 45 BC. This book is a treatise on the theory of ethics, very popular during the Renaissance. The first line of Lorem Ipsum, 'Lorem ipsum dolor sit amet..', comes from a line in section 1.10.32. The standard chunk of Lorem Ipsum used since the 1500s is reproduced below for those interested. Sections 1.10.32 and 1.10.33 from 'de Finibus Bonorum et Malorum' by Cicero are also reproduced in their exact original form, accompanied by English versions from the 1914 translation by H. Rackham.",
    keepContentOpened: false,
    hideViewMore: false,
    maxHeight: 32,
    viewMoreText: '',
    viewLessText: '',
    customClass: 'ember-badge-success p8',
  },
};
