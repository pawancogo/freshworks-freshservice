import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'ui-components/advanced-filter/advanced-filter-row/msp/autocomplete-option',
  component: 'UiComponents/AdvancedFilter/AdvancedFilterRow/Msp/AutocompleteOption',
  argTypes: {
    options: { control: 'object' },
    select: { control: 'object' }
  }
};

const Template = (args) => ({
  template: hbs`
    <UiComponents::AdvancedFilter::AdvancedFilterRow::Msp::AutocompleteOption
      @options={{this.options}}
      @select={{this.select}}
      @id="test-autocomplete"
      as |option select|
    >
      {{option.name}}
    </UiComponents::AdvancedFilter::AdvancedFilterRow::Msp::AutocompleteOption>
  `,
  context: args,
});

export const Default = Template.bind({});
Default.args = {
  options: [
    { name: 'Dev', email: 'dev@example.com' },
    { name: 'HR', workspace: { name: 'Client 1' } },
    { name: 'Agents', belongs_to_workspaces: [{ name: 'Client 2' }] },
		{ name: 'Contact', workspaces: [{ name: 'Client 3' }] },
  ],
  select: {
    selected: null,
    highlighted: null,
    loading: false
  }
};
