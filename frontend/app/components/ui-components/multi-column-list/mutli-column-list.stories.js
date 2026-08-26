import { hbs } from 'ember-cli-htmlbars';

import { action } from '@storybook/addon-actions';

export default {
  title: 'ui-components/mutli-column-list',
  component: 'UiComponentsMutliColumnList',
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
                <UiComponents::MultiColumnList
                    @title={{this.title}}
                    @columnsList = {{this.columnsList}}
                    @onRowSelect={{this.onRowSelect}}
                />
            `,

      context: {
        ...args,
        onRowSelect: (column, row, event) =>
          action('Row selected')(column, row, event),
      },
    };
  },

  name: 'Default',

  argTypes: {
    title: {
      description: 'Title for the component',

      type: 'string',
    },

    columnsList: {
      description: 'Array of Column objects',

      type: 'object',
    },

    onRowSelect: {
      description: 'Row select callback',

      type: 'function',
    },
  },

  args: {
    title: 'Select Channels to add',

    columnsList: [
      {
        name: 'teams',
        title: 'Teams',
        icon: 'people-team',
        isMultiSelect: false,
        rowIdProperty: 'id',
        rowTitleProperty: 'title',
        errorMessage: '',
        emptyMessage: '',
        loadingMessage: '',

        rows: [
          {
            id: 1,
            title: 'Team 1',
          },
          {
            id: 2,
            title: 'Team 2',
          },
        ],
      },
      {
        name: 'channels',
        title: 'Channels',
        icon: 'chat-outline',
        isMultiSelect: true,
        rowIdProperty: 'id',
        rowTitleProperty: 'title',
        rowCheckedProperty: 'isChecked',
        errorMessage: '',
        emptyMessage: '',
        loadingMessage: '',

        rows: [
          {
            id: 1,
            title: 'Channel 1',
            isChecked: false,
          },
          {
            id: 2,
            title: 'Channel 2',
            isChecked: true,
          },
        ],
      },
    ],
  },
};

export const ErrorAndEmptyMessage = {
  render: (args) => {
    return {
      template: hbs`
                <UiComponents::MultiColumnList
                  @title={{this.title}}
                  @columnsList = {{this.columnsList}}
                  @onRowSelect={{this.onRowSelect}}
                />
            `,

      context: {
        ...args,
        onRowSelect: (column, row, event) =>
          action('Row selected')(column, row, event),
      },
    };
  },

  name: 'Error and Empty Message',

  args: {
    title: 'Select Channels to add',

    columnsList: [
      {
        name: 'teams',
        title: 'Teams',
        icon: 'people-team',
        isMultiSelect: false,
        rowIdProperty: 'id',
        rowTitleProperty: 'title',
        errorMessage: 'Unable to fetch Teams',
        showError: true,
        emptyMessage: '',
        loadingMessage: '',

        rows: [
          {
            id: 1,
            title: 'Team 1',
          },
          {
            id: 2,
            title: 'Team 2',
          },
        ],
      },
      {
        name: 'channels',
        title: 'Channels',
        icon: 'chat-outline',
        isMultiSelect: true,
        rowIdProperty: 'id',
        rowTitleProperty: 'title',
        rowCheckedProperty: 'isChecked',
        errorMessage: '',
        emptyMessage: 'Select Teams to get Channels',
        loadingMessage: '',
        rows: [],
      },
    ],
  },
};

export const LoadingMessageAndCustomFooter = {
  render: (args) => {
    return {
      template: hbs`
                <UiComponents::MultiColumnList
                  @title={{this.title}}
                  @columnsList = {{this.columnsList}}
                  @onRowSelect={{this.onRowSelect}}
                as |column|>
                  <column.footer>
                    <span>Custom Footer</span>
                  </column.footer>
                </UiComponents::MultiColumnList>
            `,

      context: {
        ...args,
        onRowSelect: (column, row, event) =>
          action('Row selected')(column, row, event),
      },
    };
  },

  name: 'Loading message and custom footer',

  args: {
    title: 'Select Channels to add',

    columnsList: [
      {
        name: 'teams',
        title: 'Teams',
        icon: 'people-team',
        isMultiSelect: false,
        rowIdProperty: 'id',
        rowTitleProperty: 'title',
        errorMessage: '',
        emptyMessage: '',
        loadingMessage: '',

        rows: [
          {
            id: 1,
            title: 'Team 1',
          },
          {
            id: 2,
            title: 'Team 2',
          },
        ],
      },
      {
        name: 'channels',
        title: 'Channels',
        icon: 'chat-outline',
        isMultiSelect: true,
        rowIdProperty: 'id',
        rowTitleProperty: 'title',
        rowCheckedProperty: 'isChecked',
        errorMessage: '',
        emptyMessage: '',
        loadingMessage: 'Fetching Channels',
        isLoading: true,
        rows: [],
      },
    ],
  },
};

export const CustomRowForTeamsColumn = {
  render: (args) => {
    return {
      template: hbs`
                <UiComponents::MultiColumnList
                  @title={{this.title}}
                  @columnsList = {{this.columnsList}}
                  @onRowSelect={{this.onRowSelect}}
                as |column|>
                  <column.row as |args|>
                    <div>{{args.row.title}}</div>
                  </column.row>
                </UiComponents::MultiColumnList>
            `,

      context: {
        ...args,
        onRowSelect: (column, row, event) =>
          action('Row selected')(column, row, event),
      },
    };
  },

  name: 'Custom row for teams column',

  args: {
    title: 'Select Channels to add',

    columnsList: [
      {
        name: 'teams',
        title: 'Teams',
        icon: 'people-team',
        isMultiSelect: false,
        rowIdProperty: 'id',
        rowTitleProperty: 'title',
        errorMessage: '',
        emptyMessage: '',
        loadingMessage: '',

        rows: [
          {
            id: 1,
            title: 'Team 1',
          },
          {
            id: 2,
            title: 'Team 2',
          },
        ],

        isCustomRow: true,
      },
      {
        name: 'channels',
        title: 'Channels',
        icon: 'chat-outline',
        isMultiSelect: true,
        rowIdProperty: 'id',
        rowTitleProperty: 'title',
        rowCheckedProperty: 'isChecked',
        errorMessage: '',
        emptyMessage: '',
        loadingMessage: '',
        isLoading: false,

        rows: [
          {
            id: 1,
            title: 'Channel 1',
            isChecked: false,
          },
          {
            id: 2,
            title: 'Channel 2',
            isChecked: true,
          },
        ],
      },
    ],
  },
};

export const CustomRowForBothColumns = {
  render: (args) => {
    return {
      template: hbs`
                <UiComponents::MultiColumnList
                  @title={{this.title}}
                  @columnsList = {{this.columnsList}}
                  @onRowSelect={{this.onRowSelect}}
                as |column|>
                  <column.row as |args|>
                  {{#if (eq args.column.name 'teams')}}
                    <div>{{args.row.title}}</div>
                  {{else}}
                    <span>{{args.row.title}}</span>
                  {{/if}}
                  </column.row>
                </UiComponents::MultiColumnList>
            `,

      context: {
        ...args,
        onRowSelect: (column, row, event) =>
          action('Row selected')(column, row, event),
      },
    };
  },

  name: 'Custom row for both columns',

  args: {
    title: 'Select Channels to add',

    columnsList: [
      {
        name: 'teams',
        title: 'Teams',
        icon: 'people-team',
        isMultiSelect: false,
        rowIdProperty: 'id',
        rowTitleProperty: 'title',
        errorMessage: '',
        emptyMessage: '',
        loadingMessage: '',

        rows: [
          {
            id: 1,
            title: 'Team 1',
          },
          {
            id: 2,
            title: 'Team 2',
          },
        ],

        isCustomRow: true,
      },
      {
        name: 'channels',
        title: 'Channels',
        icon: 'chat-outline',
        isMultiSelect: true,
        rowIdProperty: 'id',
        rowTitleProperty: 'title',
        rowCheckedProperty: 'isChecked',
        errorMessage: '',
        emptyMessage: '',
        loadingMessage: '',
        isLoading: false,

        rows: [
          {
            id: 1,
            title: 'Channel 1',
            isChecked: false,
          },
          {
            id: 2,
            title: 'Channel 2',
            isChecked: true,
          },
        ],

        isCustomRow: true,
      },
    ],
  },
};
