import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
  title: 'ui-components/pagination',
  component: 'UiComponentsPagination',
};

export const FullPagination = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                <UiComponents::Pagination
                  @pageBasedType            = {{this.pageBasedType}}
                  @count                    = {{this.count}}
                  @perPage                  = {{this.perPage}}
                  @page                     = {{this.page}}
                  @updateCount              = {{this.updateCount}}
                  @showPaginationDetails    = {{this.showPaginationDetails}} 
                  @onPerPageChange          = {{this.onPerPageChange}}
                  @onPageChange             = {{this.onPageChange}}>
                </UiComponents::Pagination>
            `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
      },
    };
  },

  name: 'Full pagination',

  // your arg types goes here. ArgsTable is constructed from this param. This also decides whether an argument is available for live edit in the controls pane
  argTypes: {
    pageBasedType: {
      description:
        '`Boolean` When true shows full pagination mode. Defaults to `false` ',

      type: 'boolean',

      control: {
        disable: true,
      },
    },

    count: {
      description: '`Number` Total number of items',

      type: 'number',
    },

    perPage: {
      description: '`Number` Number of items per page. Defaults to `30`',

      type: 'number',
    },

    page: {
      description: '`Number` Current page number',

      type: 'number',
    },

    updateCount: {
      description:
        '`Boolean` Allows user update of perPage count.  Defaults to `false`',

      type: 'boolean',
    },

    showPaginationDetails: {
      description:
        '`Boolean` Displays pagination info in full pagination mode Eg: Showing 1 to 10 of 50. Defaults to `false`',

      type: 'boolean',
    },

    onPageChange: {
      description: '`Function` Called when current page is changed',

      control: {
        disable: true,
      },
    },

    onPerPageChange: {
      description:
        '`Function` Called when perPage count is change. Applicable when update count is `true`',

      control: {
        disable: true,
      },
    },
  },

  // your args goes here. There are the default values for the arg types.
  args: {
    pageBasedType: true,
    count: 50,
    perPage: 10,
    page: 1,
    updateCount: true,
    showPaginationDetails: true,
    onPageChange: () => action('onPageChange')(),
    onPerPageChange: () => action('onPerPageChange')(),
  },
};

export const MiniPagination = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                <UiComponents::Pagination
                    @pageBasedType            = {{this.pageBasedType}}
                    @count                   = {{this.count}}
                    @perPage                 = {{this.perPage}}
                    @page                    = {{this.page}}
                    @showLegend              = {{this.showLegend}}
                    @onPerPageChange          = {{this.onPerPageChange}}
                    @onPageChange             = {{this.onPageChange}}>
                </UiComponents::Pagination>
            `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
      },
    };
  },

  name: 'Mini pagination',

  // your args goes here. There are the default values for the arg types.
  args: {
    pageBasedType: false,
    count: 50,
    perPage: 10,
    page: 1,
    showLegend: true,
    onPageChange: () => action('onPageChange')(),
  },
};
