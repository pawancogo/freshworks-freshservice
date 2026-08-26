import { hbs } from 'ember-cli-htmlbars'; // always required
import { action } from '@storybook/addon-actions'; // only required if any callback function is passed as argument to the component
import {A} from '@ember/array'; // only required if an ember array is passed as argument to the component

export default {
  title: 'ui-components/progress-chart',
  component: 'UiComponentsProgressChart',
  parameters: {
    docs: {
      description: {
        component: "The ProgressChart component is used to display a series of progress bars, each representing a data item with a title, badge content, progress value, and total text. It supports customizable options for appearance and behavior, and allows interaction through click events."
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
          <UiComponents::ProgressChart
            @chartData={{this.chartData}}
            @options={{this.options}}
            @onChartClick={{this.onChartClick}}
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
    chartData: {
      type: 'array',
      description: 'An array of data objects to be displayed as progress bars. Each object should contain title, badgeContent, progress, total and totalText properties.',
    },
    options: {
      type: 'object',
      description: 'An object containing configuration options for the progress chart, such as strokeWidth, animation, backgroundColor, progressColour, and overflowColour.',
    },
    onChartClick: {
      type: 'function',
      description: 'Callback function triggered when a progress bar is clicked. Receives the data object of the clicked bar as an argument.',
    }
  },

  args: {
    chartData: A([
      { title: 'Task 1', badgeContent: 'High', progress: 70, total: 100, totalText: '100%' },
      { title: 'Task 2', badgeContent: 'Medium', progress: 50, total: 100, totalText: '100%' }
    ]),
    options: {
      strokeWidth: 6,
      animation: true,
      backgroundColor: '#EBEFF3',
      progressColour: '#039BE5',
      overflowColour: '#EF263C'
    },
    onChartClick: () => action('Chart item clicked')(),
  },
};