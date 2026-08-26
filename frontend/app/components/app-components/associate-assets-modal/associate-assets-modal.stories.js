import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'app-components/associate-assets-modal',
  component: 'AppComponentsAssociateAssetsModal',
  parameters: {
    docs: {
      description: {
        component: 'This is the asset association pane available to use across modules. example usage : ticket details page'
      }
    },
  }
};

// This story is an example of how to mock an api call using mirage
export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                <button type='button' class='btn btn-primary' {{on 'click' (fn (mut toggleAssetModel))}}>Associate Asset</button>
                <AppComponents::AssociateAssetsModal
                    @toggleAssetModel = {{toggleAssetModel}}
                    @isLoanerSR = {{isLoanerSR}} 
                    @onAssetAssociate = {{onAssetAssociate}}
                    @isMultiSelect = {{isMultiSelect}}
                    @disableAssetFilter = {{disableAssetFilter}}
                    @hideUsedByColumn = {{hideUsedByColumn}}
                    @modalTitle = {{modalTitle}}
                    @assetOptionIdToSelect = {{assetOptionIdToSelect}}
                    @requesterFilterOptions = {{requesterFilterOptions}}
                    @additionalQueryParams = {{additionalQueryParams}}
                    @closeAssetModal = {{onCloseAssetModal}}
                />
            `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
      },
    };
  },

  name: 'Default',

  // value 50 is based on the total count of asset types
  argTypes: {
    toggleAssetModel: {
      description: 'To show/hide the modal',

      type: 'boolean',

      table: {
        disable: true,
      },
    },

    isLoanerSR: {
      description:
        'Will be true for associating asset for loaner service requests',

      type: 'boolean',
    },

    isMultiSelect: {
      description: 'Asset type dropdown will be multiselect',

      type: 'boolean',
    },

    assetOptionIdToSelect: {
      description: 'Select option in Asset type filter to be selected',

      type: {
        name: 'select',
        required: true,
      },

      options: ['all', ...[...Array(50).keys()].map((a) => a.toString())],
    },

    disableAssetFilter: {
      description:
        'If true, asset filter will be disabled, make sure assetOptionIdToSelect has a ID value for this to work',

      type: 'boolean',

      if: {
        arg: 'assetOptionIdToSelect',
        neq: 'all',
      },
    },

    hideUsedByColumn: {
      description: 'If true, the used by column will be hidden',

      type: 'boolean',
    },

    modalTitle: {
      description: 'Title of Modal pane',

      type: 'string',
    },

    onAssetAssociate: {
      description: 'Event triggered when Associate button is pressed',

      type: 'event',

      table: {
        disable: true,
      },
    },

    onCloseAssetModal: {
      description: 'Event triggered when asset associate modal is closed',

      type: 'event',

      table: {
        disable: true,
      },
    },
  },

  args: {
    toggleAssetModel: false,
    isLoanerSR: false,
    isMultiSelect: true,
    disableAssetFilter: false,
    hideUsedByColumn: false,
    modalTitle: 'Associate Assets',
    assetOptionIdToSelect: 'all',
  },
};
