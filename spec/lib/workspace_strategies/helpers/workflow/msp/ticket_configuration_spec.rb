# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::Workflow::Msp::TicketConfiguration do
  let(:msp_ticket_configuration) { described_class }

  describe '#allowed_keys' do
    it '#should return the msp ticket configuration methods' do
      expect(msp_ticket_configuration.send(:allowed_keys)).to match_array(%i(workspace_data lookup_init_data department_event_options job_title_filter_options location_filter_options
              requester_group_filter_options department_filter_options entity_meta_data workspace_info agent_group workspace_filters
              send_email_to_choices sharer_choices lookup_restriction? application_user reply_emails department_list catalog_items approval_options
              job_titles locations requester_group_choices itil_placeholders? source_type_list fetch_from_email ticket_event_data supported_ticket_type?
              ticket_filter_data ticket_contact_filter_names ticket_action_for shared_entity_ticket_action_for set_requester_config set_request_for_config stage_change_event_config translate_requester_text user_belongs_to_scope?
              can_populate_value? catalog_items_filter catalog_categories_filter all_catalog_items
      ))
    end
  end

  describe '#msp_ticket_event_data' do
    it '#should return nil for msp ticket_events' do
      expect(msp_ticket_configuration.send(:msp_ticket_event_data, :testing_event)).to be_nil
    end
  end

  describe '#msp_supported_ticket_type?' do
    it '#should return true if ticket type is incident' do
      expect(msp_ticket_configuration.send(:msp_supported_ticket_type?, 'Incident')).to be_truthy
    end

    it '#should return false if ticket type is case' do
      expect(msp_ticket_configuration.send(:msp_supported_ticket_type?, 'Case')).to be_falsey
    end

    it '#should return true if ticket type is service request' do
      expect(msp_ticket_configuration.send(:msp_supported_ticket_type?, 'Service Request')).to be_truthy
    end

    context 'when service catalog feature is not present' do
      before do
        Account.current.features.service_catalog.destroy
      end

      it '#should return true if ticket type is incident' do
        expect(msp_ticket_configuration.send(:msp_supported_ticket_type?, 'Incident')).to be_truthy
      end

      it '#should return false if ticket type is other than incident' do
        expect(msp_ticket_configuration.send(:msp_supported_ticket_type?, 'Case')).to be_falsey
      end

      it '#should return false if ticket type is service request' do
      expect(msp_ticket_configuration.send(:msp_supported_ticket_type?, 'Service Request')).to be_falsey
    end
    end
  end

  describe '#msp_ticket_filter_data' do
    it '#should return nil for msp ticket_filters' do
      expect(msp_ticket_configuration.send(:msp_ticket_filter_data, :testing_filter)).to be_nil
    end

    context 'when workspace_id is passed', account_mode: :msp do
      context 'when workspace is global' do
        it 'should return workspace filter' do
          @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
          workspace = msp_ticket_configuration.send(:msp_ticket_filter_data, :workspace_id, options:{ any: 'any', workspace_choices: [[1, 'IT'], [2, 'HR']] })
          expect(workspace).to eq({
            name: :workspace_id,
            value: 'Client',
            domtype: :multiple_select,
            operatortype: :listArray,
            choices: [[1, 'IT'], [2, 'HR']]
          })
        end
      end

      context 'when workspace is local' do
        it 'should return workspace filter' do
          expect(msp_ticket_configuration.send(:msp_ticket_filter_data, :workspace_id)).to be_nil
        end
      end
    end
  end

  describe '#msp_ticket_contact_filter_names' do
    context 'when service catalog feature is not present' do
      before do
        Account.current.features.service_catalog.destroy
      end

      it '#should return msp ticket contact filter names' do
        expect(msp_ticket_configuration.send(:msp_ticket_contact_filter_names)).to eq(['requester'])
      end
    end

    context 'when service catalog feature is present' do
      it '#should return msp ticket contact filter names' do
        expect(msp_ticket_configuration.send(:msp_ticket_contact_filter_names)).to eq(%w(requester requested_for))
      end
    end
  end

  describe '#msp_ticket_action_for' do
    it '#should return nil for msp ticket_action' do
      expect(msp_ticket_configuration.send(:msp_ticket_action_for, :department_id)).to be_nil
    end
  end

  describe '#msp_shared_entity_ticket_action_for' do
    it '#should return nil if current workspace is global' do
      @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      expect(msp_ticket_configuration.send(:msp_shared_entity_ticket_action_for, :department_id)).to be_nil
    end

    it '#should return nil if action name is invalid' do
      expect(msp_ticket_configuration.send(:msp_shared_entity_ticket_action_for, :invalid)).to be_nil
    end

    it '#should return ticket action for department_id without msp_enabled?' do
      expect(msp_ticket_configuration.send(:msp_shared_entity_ticket_action_for, :department_id)).to eq({
        name: :department_id,
        value: 'Set Department as',
        unique_action: true,
        domtype: :dropdown_blank,
        data_url: '/search/autocomplete/departments',
        choices: []
      })
    end

    it 'should return ticket action for department_id with msp_enabled?' do
      expect_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      expect(msp_ticket_configuration.send(:msp_shared_entity_ticket_action_for, :department_id)).to eq({
        name: :department_id,
        value: 'Set Company as',
        unique_action: true,
        domtype: :dropdown_blank,
        data_url: '/search/autocomplete/departments',
        choices: []
      })
    end

    it 'should return share_ticket_with action' do
      expect(msp_ticket_configuration.send(:msp_shared_entity_ticket_action_for, :share_ticket_with, options: { add_sharer_choices: [1, 2, 3] })).to eq({
        choices: [1, 2, 3],
        domtype: :multiple_select,
        name: :share_ticket_with,
        unique_action: true,
        value: 'Share Ticket With'
      })
    end

    it 'should return send_email_to action' do
      expect(msp_ticket_configuration.send(:msp_shared_entity_ticket_action_for, :send_email_to, options: { send_email_to_choices: [1, 2, 3], reply_emails: [[1, 'support@local.com']] })).to eq({
        choices: [1, 2, 3],
        domtype: :email_select,
        from_email_choices: [[1, 'support@local.com']],
        name: :send_email_to,
        value: 'Send Email to'
      })
    end
  end
end
