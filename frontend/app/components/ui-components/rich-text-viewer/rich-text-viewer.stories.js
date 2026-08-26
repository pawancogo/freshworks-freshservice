import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'ui-components/rich-text-viewer',
  component: 'UiComponentsRichTextViewer',
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
                <UiComponents::RichTextViewer
                  @content={{this.content}}
                  @contentAlreadyThemed={{this.contentAlreadyThemed}}
                />
            `,

      context: {
        ...args
      },
    };
  },

  name: 'Default',

  argTypes: {
    content: {
      description: 'HTML that should be shown',

      type: 'string',
    },
    contentAlreadyThemed: {
      description:
        '[Optional] Set this to "true" if the content is already themed',
      type: { name: "boolean" },
    }
  },

  args: {
    content: `
          <div style='color: #ff4500; background-color: rgba(173, 216, 230, 0.7); border: 2px solid #4682b4; padding: 8px;'>
            <h2 style='color: rgb(255, 99, 71); margin-bottom: 8px;'>Sample Heading</h2>
            <p style='color: #1e90ff; background-color: #f0e68c; border: 1px solid #000080; padding: 4px;'>
              This is a paragraph with a background color, border, and text color specified in different formats.
            </p>
						<p style='color: #00ffe1; background-color: #345eeb; border: 1px solid #141014; padding: 4px;'>
              This is a second paragraph with a background color, border, and text color specified in different formats.
            </p>
						<a style='color: #0a0901;'>Sample hyperlink</a>
          </div>
        `,
  },
};
