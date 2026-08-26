import { hbs } from 'ember-cli-htmlbars';

import { action } from '@storybook/addon-actions';

export default {
  title: 'ui-components/ui-accordion',
  component: 'UiComponentsUiAccordion',
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                {{#if this.translationsLoaded}}
                    <div class='modal-canned-response-carousel-container'>
                        <UiComponents::UiAccordion
                            @onShow={{this.onShow}}
                            @onAfterShow={{this.onAfterShow}}
                            @animation={{this.animation}}
                            as |accordion|>
                                <accordion.item
                                    @expandOnInit={{this.expandOnInit}}
                                    @isDisabled={{this.isDisabled}}
                                    @name={{this.name}}
                                    as |item|>
                                        <item.header>
                                            <div class='accordion-header'>
                                                <span class='pull-left {{if item.isExpanded 'is-expanded'}}'> {{svg-jar (if item.isExpanded 'chevron-up' 'chevron-right') class='chevron-icon ember-svg size-16' role='presentation'}} </span>
                                                <span class='item-title ellipsis'>This is ui-accordion header</span>
                                            </div>
                                        </item.header>
                                        <div class='accordion-panel'>
                                            <item.panel>
                                                <p>This is ui-accordion panel description</p>
                                            </item.panel>
                                        </div>
                                </accordion.item>
                        </UiComponents::UiAccordion>
                    </div>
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
    expandOnInit: {
      type: 'boolean',

      description: 'Whether or not to expand this item on init',
    },

    isDisabled: {
      type: 'boolean',

      description:
        'Whether or not this item should be disabled (user will not be able to expand it)',
    },

    animation: {
      type: 'boolean',

      description: 'Whether or not it should animate items',
    },

    name: {
      type: 'string',

      description:
        "A canonical name to refer to an accordion-item (e.g. 'item-1')",
    },

    onShow: {
      type: 'callback',

      description: 'Event triggered when Associate button is pressed',

      table: {
        disable: true,
      },
    },

    onAfterShow: {
      type: 'callback',

      description: 'Event triggered when Associate button is pressed',

      table: {
        disable: true,
      },
    },
  },

  args: {
    expandOnInit: false,
    isDisabled: false,
    name: 'item-1',
    animation: true,
    onShow: action('onShow'),
    onAfterShow: action('onAfterShow'),
  },
};
