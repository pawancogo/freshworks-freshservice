# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::Workflow::Msp::TaskConfiguration do
  let(:msp_task_configuration) { described_class }

  describe '#allowed_keys' do
    it '#should return the msp task configuration methods' do
      expect(msp_task_configuration.send(:allowed_keys)).to match_array(%i(workspace_data lookup_init_data department_event_options job_title_filter_options location_filter_options
              requester_group_filter_options department_filter_options entity_meta_data workspace_info agent_group workspace_filters
              send_email_to_choices sharer_choices lookup_restriction? application_user reply_emails department_list catalog_items approval_options
              job_titles locations requester_group_choices itil_placeholders? source_type_list fetch_from_email task_event_data task_filter_data task_action_for set_requester_config set_request_for_config stage_change_event_config translate_requester_text user_belongs_to_scope?
              can_populate_value? catalog_items_filter catalog_categories_filter all_catalog_items
      ))
    end
  end

  describe '#msp_task_event_data' do
    it 'should return nil for msp task_event' do
      expect(msp_task_configuration.send(:msp_task_event_data, :department_id)).to be_nil
    end
  end

  describe '#msp_task_filter_data' do
    it 'should return nil for msp task_filter' do
      expect(msp_task_configuration.send(:msp_task_filter_data, :department_id)).to be_nil
    end
  end

  describe '#msp_task_action_for' do
    it 'should return nil for msp task_action' do
      expect(msp_task_configuration.send(:msp_task_action_for, :department_id)).to be_nil
    end
  end
end
