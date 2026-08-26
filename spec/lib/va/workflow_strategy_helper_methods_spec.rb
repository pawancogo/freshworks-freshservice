# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Va::WorkflowStrategyHelperMethods do
  include WorkspaceHelper
  include FormFieldTestHelper

  let(:workflow_strategy_helper) { Object.new.extend(Va::WorkflowStrategyHelperMethods) }
  let(:none) { ['', 'None'] }

  describe '#add_workspace_filters', account_mode: :msp do
    it '#should return basic client fields' do
      filter_hash = {}
      workspace_form_mock = instance_double('workspace_form')
      allow(Account).to receive_message_chain(:current, :workspace_form_from_cache).and_return(workspace_form_mock)
      allow(workspace_form_mock).to receive(:active_fields).and_return([])
      workflow_strategy_helper.send(:add_workspace_filters, filter_hash, {})
      workspace_filters = filter_hash['workspace']

      expect(workspace_filters.size).to eq(2)
      expect(workspace_filters.first).to eq({
        name: :client_display_id,
        value: 'Client Name',
        domtype: :autocomplete_multiple_select,
        operatortype: :multi_dropdown,
        data_url: '/search/autocomplete/workspaces',
        choices: []
      })

      expect(workspace_filters.second).to eq({
        name: :email_domain,
        value: 'Client Email Domain',
        domtype: :text,
        operatortype: :text
      })
    end
  end

  describe '#add_workspace_custom_filters', account_mode: :msp do
    before do
      allow_any_instance_of(WorkspaceFormFieldChoice).to receive(:push_to_central_v2)
      @account.workspace_form.destroy if @account.workspace_form
      workspace_form = @account.build_workspace_form(name: 'Workspace Form'.freeze, fields: FormService::ClientFields.get_default_fields)
      workspace_form.save!
      create_custom_field(:dropdown, choices: [{id: 1, value: 'FirstChoice', position: 1}, {id: 2, value: 'SecondChoice', position: 2}])
      create_custom_field(:text)
      create_custom_field(:date)
    end

    def form
      @account.workspace_form_from_cache
    end

    def field_class
      WorkspaceFormField
    end

    after do
      @account.workspace_form&.destroy
      @account.clear_workspace_form_from_cache
    end

    it '#should add workspace custom fields' do
      workspace_fields = []
      workflow_strategy_helper.send(:add_workspace_custom_filters, workspace_fields, { none: none, line_separator: '<hr/>'})

      expect(workspace_fields.size).to eq(3)

      # veirfy line break
      expect(workspace_fields[0]).to eq({
        name: -1,
        value: "<hr/>"
      })
      expect(workspace_fields[1]).to eq({
        name: 'cf_dropdown',
        value: 'customdropdown',
        field_type: :custom_dropdown,
        domtype: 'dropdown_blank',
        choices: [['', 'None'], ["1", 'FirstChoice'], ["2", 'SecondChoice']],
        action: :set_custom_field,
        operatortype: 'multi_select_choicelist',
        effective_domtype: 'dropdown_blank',
      })
      expect(workspace_fields[2]).to eq({
        name: 'cf_custom_date',
        value: 'customdate',
        field_type: :custom_date,
        domtype: 'date',
        choices: [],
        action: :set_custom_field,
        operatortype: 'date',
        effective_domtype: 'date',
      })
    end
  end
end
