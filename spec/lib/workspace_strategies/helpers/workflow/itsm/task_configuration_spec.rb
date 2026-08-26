# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::Workflow::Itsm::TaskConfiguration do
  let(:itsm_task_configuration) { described_class }

  let(:any) { ['--', 'Any'] }

  describe '#allowed_keys' do
    it '#should return the itsm task configuration methods' do
      expect(itsm_task_configuration.send(:allowed_keys)).to match_array(%i(workspace_data lookup_init_data department_event_options job_title_filter_options location_filter_options
              requester_group_filter_options department_filter_options entity_meta_data workspace_info agent_group workspace_filters
              send_email_to_choices sharer_choices lookup_restriction? application_user reply_emails department_list catalog_items approval_options
              job_titles locations requester_group_choices itil_placeholders? source_type_list fetch_from_email task_event_data task_filter_data task_action_for set_requester_config set_request_for_config stage_change_event_config translate_requester_text user_belongs_to_scope?
              can_populate_value? catalog_items_filter catalog_categories_filter all_catalog_items
      ))
    end
  end

  describe '#itsm_task_event_data' do
    context '#workspace' do
      before do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      end

      it '#should raise error if any key is not passed in options for workspace filter' do
        expect { itsm_task_configuration.send(:itsm_task_event_data, :workspace_id) }.to raise_error(NameError, /undefined local variable or method 'any'/)
      end

      it '#should raise error if workspace choice is not passed in options for workspace filter' do
        expect { itsm_task_configuration.send(:itsm_task_event_data, :workspace_id, options: { any: any }) }.to raise_error(NameError, /undefined local variable or method 'workspace_choices'/)
      end

      it '#should return empty hash if it\'s not a multi_workspace_mode' do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
        expect(itsm_task_configuration.send(:itsm_task_event_data, :workspace_id)).to eq(nil)
      end

      it '#should return workspace filter' do
        expect(itsm_task_configuration).to receive(:workflow_workspace_data).and_call_original
        workspace_filter = itsm_task_configuration.send(:itsm_task_event_data, :workspace_id, options: { any: any, workspace_choices: [[1, 'IT'], [2, 'HR']] })
        expect(workspace_filter).to eq([
          :workspace_id,
          :workspace,
          :dropdown,
          [['--', 'Any'], [1, 'IT'], [2, 'HR']],
          2
        ])
      end
    end

    it '#should return nil if event name not matched' do
      expect(itsm_task_configuration.send(:itsm_task_event_data, :testing_event)).to be_nil
    end
  end

  describe '#itsm_task_filter_data' do
    context '#workspace' do
      before do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      end

      it '#should raise error if any key is not passed in options for workspace filter' do
        expect { itsm_task_configuration.send(:itsm_task_filter_data, :workspace_id) }.to raise_error(NameError, /undefined local variable or method 'any'/)
      end

      it '#should raise error if workspace choice is not passed in options for workspace filter' do
        expect { itsm_task_configuration.send(:itsm_task_filter_data, :workspace_id, options: { any: any }) }.to raise_error(NameError, /undefined local variable or method 'workspace_choices'/)
      end

      it '#should return empty hash if it\'s not a multi_workspace_mode' do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
        expect(itsm_task_configuration.send(:itsm_task_filter_data, :workspace_id)).to eq(nil)
      end

      it '#should return workspace filter' do
        expect(itsm_task_configuration).to receive(:workflow_workspace_data).and_call_original
        workspace_filter = itsm_task_configuration.send(:itsm_task_filter_data, :workspace_id, options: { any: any, workspace_choices: [[1, 'IT'], [2, 'HR']] })
        expect(workspace_filter).to eq({
          name: :workspace_id,
          value: 'workspace',
          domtype: :multiple_select,
          operatortype: :listArray,
          choices: [[1, 'IT'], [2, 'HR']]
        })
      end
    end

    it '#should return nil if filter name not matched' do
      expect(itsm_task_configuration.send(:itsm_task_filter_data, :testing_filter)).to be_nil
    end
  end

  describe '#itsm_task_action_for' do
    it '#should return workspace action' do
      @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      expect(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      workspace_filter = itsm_task_configuration.send(:itsm_task_action_for, :workspace_id, options: { any: any, workspace_choices: [[1, 'IT'], [2, 'HR']] })
      expect(workspace_filter).to eq({
        name: :workspace_id,
        value: 'Assign to Workspace',
        domtype: :dropdown,
        choices: [[1, 'IT'], [2, 'HR']],
        unique_action: true
      })
    end

    it '#should return nil if action name not matched' do
      expect(itsm_task_configuration.send(:itsm_task_action_for, :testing_action)).to be_nil
    end
  end
end
