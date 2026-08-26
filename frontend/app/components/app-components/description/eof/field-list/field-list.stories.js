import { hbs } from "ember-cli-htmlbars";

export default {
  title: "app-components/description/eof/field-list",
  component: "AppComponentsDescriptionEofFieldList",
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                {{#if this.translationsLoaded }}
                    <div class="module-details-description-wrapper">
                        <div class="eof-wrapper">
                            <ul id="asset-info" class="additional-info">
                                <AppComponents::Description::Eof::FieldList
                                    @entityData = {{entityData}}
                                    @type       = {{entityType}}
                                />
                            </ul>
                        </div>
                    </div>
                {{/if}}
            `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
      },
    };
  },

  name: "Default",

  argTypes: {
    entityData: {
      type: {
        name: "object",
        required: true,
      },

      description: "Fields",
    },

    entityType: {
      description: "Placeholder for the input",

      type: {
        name: "string",
      },
    },
  },

  args: {
    entityData: {
      3: {
        form_data: [
          {
            id: "3",
            name: "cf_select_action_that_needs_to_be_taken_for_this_software",
            type: 1003,
            label: "Select action that needs to be taken for this software",
            value: "Transfer Ownership",
            options: "dynamic",
            choiceId: "45da6d14-8eff-41b0-a3fb-89e55a71c707",

            options_meta: [
              {
                id: "lJsiLObe1pRhEmqapo4ru6HrEnBEbR9h",
                name: "cf_transfer_ownership_to",
                type: 501,
                label: "Transfer ownership to",
                value: "esmuser <hari.fw.testing@gmail.com>",
              },
              {
                id: "lJsiLObe1pRhEmqapo4ru6HrEnBEbR9h",
                name: "cf_transfer_ownership_to",
                type: 501,
                label: "Transfer ownership to",
                value: "esmuser <hari.fw.testing@gmail.com>",
              },
              {
                id: "7SB7XhMUxIBIsJ8oO7kEB5037Po7CiCV",
                name: "cf_software_user_name",
                type: 1001,
                label: "Software user name",
                value: "Software Freshservice 1111",
              },
            ],
          },
        ],

        workspace_id: 2,
        software_name: "Freshservice",
      },

      common_fields: [
        {
          id: "e2d06292-8c43-4c96-b700-73b577147f95",
          name: "cf_software_user1",
          type: 1001,
          label: "Software user1",
          value: "Software common field user1",
        },
        {
          id: "e550d461-bf77-4c2f-b0b7-4cafbe7afc9e",
          name: "cf_software_user_2",
          type: 1008,
          label: "Software User 2",
          value: "Software common field user2",
        },
      ],
    },

    entityType: "software",
  },
};

export const Asset = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                {{#if this.translationsLoaded }}
                    <div class="module-details-description-wrapper">
                        <div class="eof-wrapper">
                            <ul id="asset-info" class="additional-info">
                                <AppComponents::Description::Eof::FieldList
                                    @entityData = {{entityData}}
                                    @type       = {{entityType}}
                                />
                            </ul>
                        </div>
                    </div>
                {{/if}}
            `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
      },
    };
  },

  name: "Asset",

  argTypes: {
    entityData: {
      type: {
        name: "object",
        required: true,
      },

      description: "Fields",
    },

    entityType: {
      description: "Placeholder for the input",

      type: {
        name: "string",
      },
    },
  },

  args: {
    entityData: {
      common_fields: [
        {
          id: "5cd31d4f-7045-4d2b-9ae1-1d61819f2e14",
          name: "cf_test_1",
          type: 1001,
          label: "Test 1",
          value: "Test 123",
        },
      ],

      assets_form_data: [
        {
          7: {
            form_data: [
              {
                id: "9zwBrtjfmdw4A2ytXdjR3no0UWR1nYpW",
                name: "cf_transfer_ownership_to",
                type: 501,
                label: "Transfer ownership to",
                value: "esmuser <hari.fw.testing@gmail.com>",
              },
              {
                id: "4eNbjYnhyWzkb0gwG515msmmwByz9EzE",
                name: "cf_transferer_name",
                type: 1001,
                label: "Transferer Name",
                value: "Asset 11111",
              },
            ],

            asset_name: "Asset 1",
            workspace_id: 2,
          },
        },
      ],
    },

    entityType: "asset",
  },
};
