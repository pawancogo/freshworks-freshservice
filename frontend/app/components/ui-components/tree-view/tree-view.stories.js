import { hbs } from 'ember-cli-htmlbars';

import { action } from '@storybook/addon-actions';
import { set } from '@ember/object';

const hierarchyData = [
  { id: 1, label: 'Root Node', parentId: null },
  { id: 2, label: 'Disk', parentId: 1 },
  { id: 3, label: 'AWS Disk', parentId: 2 },
  { id: 4, label: 'Volume', parentId: 3 },
  { id: 5, label: 'Azure Disk', parentId: 2 },
  { id: 6, label: 'Host', parentId: 1 },
  { id: 7, label: 'VM Ware', parentId: 6 },
];

export default {
  title: 'ui-components/tree-view',
  component: 'UiComponents::TreeView',
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
					<div style='width: 500px; margin: auto;'>
						<div class='tree-view-select-field'>
							<UiComponents::FormFields::TreeViewSelectField
								@schema                     =   {{this.treeViewSelectField}}
								@model						=	{{this.treeViewSelectField.model}}
								@onFieldChange				=	{{fn this.onFieldChange this}} />
						</div>
						<UiComponents::TreeView
							@data						=	{{this.data}}
							@onNodeClick				=	{{fn this.onNodeClick this}}
							@selectedNodeId				=	{{this.selectedNodeId}}
							@displayHierarchicalView	=	{{this.displayHierarchicalView}}
							@recordIdPath				=	{{this.recordIdPath}}
							@parentIdPath				=	{{this.parentIdPath}}
							@labelPath					=	{{this.labelPath}}>
							<h3 id='treeLabel' class='bold title-normal pt24 pl24 pb12'>
								<span class='back-btn' tabindex='-1' role='button' {{on 'click' (fn (mut this.displayHierarchicalView) false) }}>
									{{svg-jar 'arrow-left' class='ember-svg size-16'}}
								</span>
								Hierarchy view
							</h3>
						</UiComponents::TreeView>
					</div>
                `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),

        onNodeClick: function (self, node) {
          set(self, 'selectedNodeId', node.id);
          set(self.treeViewSelectField, 'model.dropdown', node.id);
          action(`${node.label} Node was clicked`)();
        },

        onFieldChange: function (self, model, property, value) {
          if (property === 'viewHierarchy') {
            set(self, 'displayHierarchicalView', value);
          } else {
            set(self, 'selectedNodeId', model.dropdown);
          }
        },
      },
    };
  },

  name: 'Default',

  argTypes: {
    data: {
      description: 'Flat Data set, to be passed along with Path configs',

      type: {
        name: 'array',
        required: true,
      },
    },

    treeData: {
      description:
        'Tree level data, each node should contain children: Array and label',

      type: {
        name: 'object',
        required: false,
      },
    },

    selectedNodeId: {
      description:
        'Node Id that needs to be marked as selected, should be set on node item click or can be passed as arg to preselect',

      type: {
        name: 'number',
        required: false,
      },
    },

    recordIdPath: {
      description: 'Record primary key, required if @data arg is passed.',

      type: {
        name: 'string',
        required: true,
      },
    },

    parentIdPath: {
      description:
        'Record parent record id path, required if @data arg is passed.',

      type: {
        name: 'string',
        required: true,
      },
    },

    labelPath: {
      description:
        'Label path to be displayed, required if @data arg is passed.',

      type: {
        name: 'string',
        required: true,
      },
    },

    treeViewSelectField: {
      control: false,

      table: {
        disable: true,
      },
    },

    displayHierarchicalView: {
      description: 'Display or Hide hierarchy View',

      type: {
        name: 'boolean',
        required: false,
      },
    },
  },

  //treeViewSelectField
  args: {
    data: hierarchyData,
    selectedNodeId: 2,
    recordIdPath: 'id',
    parentIdPath: 'parentId',
    labelPath: 'label',
    displayHierarchicalView: true,

    treeViewSelectField: {
      showDropdown: true,
      showTreeViewToggleBtn: true,
      name: 'dropdown',
      label: 'Dropdown options',
      getChoices: hierarchyData,
      optionValuePath: 'id',
      optionLabelPath: 'label',
      renderInPlace: true,

      model: {
        dropdown: 2,
      },
    },
  },
};
