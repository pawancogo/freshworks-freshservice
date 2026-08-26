# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::Workflow::Itsm::TicketConfiguration do
  let(:itsm_ticket_configuration) { described_class }

  let(:any) { ['--', 'Any'] }

  describe '#allowed_keys' do
    it '#should return the itsm ticket configuration methods' do
      expect(itsm_ticket_configuration.send(:allowed_keys)).to match_array(%i(workspace_data lookup_init_data department_event_options job_title_filter_options location_filter_options
              requester_group_filter_options department_filter_options entity_meta_data workspace_info agent_group workspace_filters
              send_email_to_choices sharer_choices lookup_restriction? application_user reply_emails department_list catalog_items approval_options
              job_titles locations requester_group_choices itil_placeholders? source_type_list fetch_from_email ticket_event_data supported_ticket_type?
              ticket_filter_data ticket_contact_filter_names ticket_action_for shared_entity_ticket_action_for set_requester_config set_request_for_config stage_change_event_config translate_requester_text user_belongs_to_scope?
              can_populate_value? catalog_items_filter catalog_categories_filter all_catalog_items
      ))
    end
  end

  describe '#itsm_ticket_event_data' do
    it '#should return requested_item_added config' do
      expect(itsm_ticket_configuration.send(:itsm_ticket_event_data, :requested_item_added, options: { catalog_items: [1, 2, 3] })).to eq([
        :requested_item_added,
        :requested_item_added,
        :dropdown,
        [1, 2, 3],
        1
      ])
    end

    it '#should return requested_item_field config' do
      expect(itsm_ticket_configuration.send(:itsm_ticket_event_data, :requested_item_field)).to eq([
        :requested_item_field,
        :requested_item_field,
        :dropdown,
        [[:update, 'updated']],
        1
      ])
    end

    it '#should return any_requested_item_added config' do
      expect(itsm_ticket_configuration.send(:itsm_ticket_event_data, :any_requested_item_added)).to eq([
        :any_requested_item_added,
        :any_requested_item_added,
        :label,
        nil,
        0
      ])
    end

    it '#should return ticket_type config' do
      expect(itsm_ticket_configuration.send(:itsm_ticket_event_data, :ticket_type, options: { ticket_types: [%w(incident incident), %w(case case), %w(query query)] })).to eq([
        :ticket_type,
        :type,
        :dropdown,
        [['--', 'Any Type'], ['incident', 'incident'], ['case', 'case'], ['query', 'query']],
        2
      ])
    end

    it '#should return approval_status config' do
      expect(itsm_ticket_configuration.send(:itsm_ticket_event_data, :approval_status, options: { approval_options: ['Not needed', 'Peer', 'Manager'] })).to eq([
        :approval_status,
        :approval_status_changed,
        :dropdown,
        [nil, 'Not needed', 'Peer', 'Manager'],
        2
      ])
    end

    it '#should return nil if event name not matched' do
      expect(itsm_ticket_configuration.send(:itsm_ticket_event_data, :testing_event)).to be_nil
    end
  end

  describe '#itsm_supported_ticket_type?' do
    it '#should return true irrespective of ticket type' do
      expect(itsm_ticket_configuration.send(:itsm_supported_ticket_type?, 'incident')).to be_truthy
    end
  end

  describe '#itsm_ticket_filter_data' do

    context '#workspace' do
      before do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      end

      it '#should raise error if any key is not passed in options for workspace filter' do
        expect { itsm_ticket_configuration.send(:itsm_ticket_filter_data, :workspace_id) }.to raise_error(NameError, /undefined local variable or method 'any'/)
      end

      it '#should raise error if workspace choice is not passed in options for workspace filter' do
        expect { itsm_ticket_configuration.send(:itsm_ticket_filter_data, :workspace_id, options: { any: any }) }.to raise_error(NameError, /undefined local variable or method 'workspace_choices'/)
      end

      it '#should return empty hash if it\'s not a multi_workspace_mode' do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
        expect(itsm_ticket_configuration.send(:itsm_ticket_filter_data, :workspace_id)).to eq(nil)
      end

      it '#should return workspace filter' do
        expect(itsm_ticket_configuration).to receive(:workflow_workspace_data).and_call_original
        workspace_filter = itsm_ticket_configuration.send(:itsm_ticket_filter_data, :workspace_id, options: { any: any, workspace_choices: [[1, 'IT'], [2, 'HR']] })
        expect(workspace_filter).to eq({
          name: :workspace_id,
          value: 'workspace',
          domtype: :multiple_select,
          operatortype: :listArray,
          choices: [[1, 'IT'], [2, 'HR']]
        })
      end
    end

    it '#should return ticket type filter' do
      ticket_type = itsm_ticket_configuration.send(:itsm_ticket_filter_data, :ticket_type, options: { ticket_types: [%w(Incident incident)] })
      expect(ticket_type).to eq({
        name: :ticket_type,
        value: 'Type',
        domtype: :dropdown,
        choices: [%w(Incident incident)],
        operatortype: :multi_select_choicelist
      })
    end

    it '#should return service_request_cost filter' do
      service_request_cost = itsm_ticket_configuration.send(:itsm_ticket_filter_data, :service_request_cost)
      expect(service_request_cost).to eq({
        name: :service_request_cost,
        value: 'Service cost',
        place_holder: 'Cost',
        domtype: :number,
        operatortype: :hours
      })
    end

    it '#should return approval_status filter' do
      expect(itsm_ticket_configuration.send(:itsm_ticket_filter_data, :approval_status, options: { approval_options: [4, 5, 6]})).to eq({
        name: :approval_status,
        value: 'When a service approval',
        operatortype: :multi_select_choicelist,
        domtype: :dropdown,
        choices: [4, 5, 6]
      })
    end

    it '#should return requested_catalog_items filter if it\'s local workspace' do
      @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
      expect(itsm_ticket_configuration).to receive(:populate_node_choice).and_call_original
      requested_catalog_items = itsm_ticket_configuration.send(:itsm_ticket_filter_data, :requested_catalog_items)
      expect(requested_catalog_items[:name]).to eq(:requested_catalog_items)
      expect(requested_catalog_items[:value]).to eq('Requested items')
      expect(requested_catalog_items[:domtype]).to eq(:multiple_select_subconditions)
      expect(requested_catalog_items[:place_holder]).to eq('Add Items')
      expect(requested_catalog_items[:operatortype]).to eq(:listArray)
      expect(requested_catalog_items[:choices]).not_to be_blank
    end

    it '#should return nil for requested_catalog_items it it\'s global workspace' do
      @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      expect(itsm_ticket_configuration).to receive(:populate_node_choice).and_call_original
      expect(itsm_ticket_configuration.send(:itsm_ticket_filter_data, :requested_catalog_items)).to eq(nil)
    end

    it '#should return requested_catalog_categories filter if it\'s local workspace' do
      @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
      expect(itsm_ticket_configuration).to receive(:populate_node_choice).and_call_original
      requested_catalog_categories = itsm_ticket_configuration.send(:itsm_ticket_filter_data, :requested_catalog_categories)
      expect(requested_catalog_categories[:name]).to eq(:requested_catalog_categories)
      expect(requested_catalog_categories[:value]).to eq('When a service category')
      expect(requested_catalog_categories[:domtype]).to eq(:multiple_select)
      expect(requested_catalog_categories[:place_holder]).to eq('Add Categories')
      expect(requested_catalog_categories[:operatortype]).to eq(:listArray)
      expect(requested_catalog_categories[:choices]).not_to be_blank
    end

    it '#should return nil for requested_catalog_categories filter if it\'s local workspace' do
      @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      expect(itsm_ticket_configuration).to receive(:populate_node_choice).and_call_original
      expect(itsm_ticket_configuration.send(:itsm_ticket_filter_data, :requested_catalog_categories)).to eq(nil)
    end

    it '#should return freddy_suggestion filter' do
      expect(itsm_ticket_configuration.send(:itsm_ticket_filter_data, :freddy_suggestion)).to eq({
        name: :freddy_suggestion,
        value: 'Freddy Suggestion',
        domtype: :dropdown,
        operatortype: :freddy_suggest,
        choices: [[0, "\"Thank you\" message"]]
      })
    end

    it '#should return wf_department_head filter without msp_enabled?' do
      expect(itsm_ticket_configuration.send(:itsm_ticket_filter_data, :wf_department_head)).to eq({
        name: :wf_department_head,
        value:'Department Head',
        domtype: :dropdown,
        choices: [nil, [-1, 'Type to search for users']],
        operatortype: :multi_select_choicelist
      })
    end

    it '#should return wf_department_head filter with msp_enabled?' do
      expect_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      expect(itsm_ticket_configuration.send(:itsm_ticket_filter_data, :wf_department_head)).to eq({
        name: :wf_department_head,
        value: 'Company Head',
        domtype: :dropdown,
        choices: [nil, [-1, 'Type to search for users']],
        operatortype: :multi_select_choicelist
      })
    end

    it '#should return portal filter (source_portal_id) with portal choices' do
      portals = double('portals')
      allow(portals).to receive(:pluck).with(:id, :name).and_return([[1, 'Main'], [2, 'IT']])
      allow(Account.current).to receive(:portals).and_return(portals)

      result = itsm_ticket_configuration.send(:itsm_ticket_filter_data, :portal)

      expect(result).to eq(
        {
          name: :source_portal_id,
          value: I18n.t('js_translations.business_rules.filter_component.portal'),
          domtype: :dropdown,
          choices: [[1, 'Main'], [2, 'IT']],
          operatortype: :multi_select_choicelist
        }
      )
    end

    it '#should return nil if filter name not matched' do
      expect(itsm_ticket_configuration.send(:itsm_ticket_filter_data, :testing_filter)).to be_nil
    end
  end

  describe '#itsm_ticket_contact_filter_names' do
    it '#should return default requester & requested_for filter name' do
      expect(itsm_ticket_configuration.send(:itsm_ticket_contact_filter_names)).to eq(%w(requester requested_for))
    end
  end

  describe '#itsm_ticket_action_for' do
    it '#should return ticket_type action' do
      expect(itsm_ticket_configuration.send(:itsm_ticket_action_for, :ticket_type, options: { ticket_types_for_action: %w(Incident Hr) })).to eq({
        name: :ticket_type,
        value: 'Set Type as',
        domtype: :dropdown,
        choices: %w(Incident Hr),
        unique_action: true
      })
    end

    it '#should return workspace action' do
      @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      expect(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      workspace_filter = itsm_ticket_configuration.send(:itsm_ticket_action_for, :workspace_id, options: { any: any, workspace_choices: [[1, 'IT'], [2, 'HR']] })
      expect(workspace_filter).to eq({
        name: :workspace_id,
        value: 'Assign to Workspace',
        domtype: :dropdown,
        choices: [[1, 'IT'], [2, 'HR']],
        unique_action: true
      })
    end

    context '#send_approval_mail' do
      it 'should raise error if approvers_choices is not passed in options' do
        expect { itsm_ticket_configuration.send(:itsm_ticket_action_for, :send_approval_mail) }.to raise_error(NameError, /undefined local variable or method 'approvers_choices'/)
      end

      it 'should raise error if approval_choices is not passed in options' do
        expect { itsm_ticket_configuration.send(:itsm_ticket_action_for, :send_approval_mail, options: { approvers_choices: %w(Approved Declined) }) }.to raise_error(NameError, /undefined local variable or method 'approval_choices'/)
      end

      it 'should raise error if reply emails is not passed in options' do
        expect { itsm_ticket_configuration.send(:itsm_ticket_action_for, :send_approval_mail, options: { approvers_choices: %w(Approved Declined), approval_choices: %w(Submitted Closed) }) }.to raise_error(NameError, /undefined local variable or method 'reply_emails'/)
      end

      it '#should return send approval mail with parallel approvals' do
        expect(itsm_ticket_configuration).to receive(:send_approval_mail).and_call_original
        expect_any_instance_of(Account).to receive(:parallel_approvals?).exactly(2).times.and_return(true)
        approval_mail = itsm_ticket_configuration.send(:itsm_ticket_action_for, :send_approval_mail, options: { approvers_choices: %w(Approved Declined), approval_choices: %w(Submitted Closed), reply_emails: [[1, 'support@local.com']] })

        expect(approval_mail).to eq({
          name: :send_approval_mail,
          value: 'Send approval email to',
          domtype: :multiple_select,
          choices: %w(Approved Declined),
          unique_action: true,
          place_holder: 'Add Approvers',
          approval_types: %w(Submitted Closed),
          from_email_choices: [[1, 'support@local.com']],
          meta: {
            filter: {
              domtype: :approval_mail_group,
              name: 'request_for_approval',
              unique_action: true,
              value: 'Request for approval'
            },
            group: true,
            proceed_when_types: {
              1 => 'everyone', 2 => 'anyone', 3 => 'majority', 4 => 'first_responder', 5 => 'ticket_approval_status'
            },
            chain_rules: { 1 => 'everyone', 2 => 'anyone', 3 => 'majority', 4 => 'first_responder' }
          }
        })
      end

      it '#should return send approval mail without parallel approvals' do
        expect_any_instance_of(Account).to receive(:parallel_approvals?).exactly(2).times.and_return(false)
        expect(itsm_ticket_configuration).to receive(:send_approval_mail).and_call_original
        approval_mail = itsm_ticket_configuration.send(:itsm_ticket_action_for, :send_approval_mail, options: { approvers_choices: %w(Approved Declined), approval_choices: %w(Submitted Closed), reply_emails: [[1, 'support@local.com']] })

        expect(approval_mail).to eq({
          name: :send_approval_mail,
          value: 'Send Approval mail to',
          domtype: :multiple_select,
          choices: %w(Approved Declined),
          unique_action: true,
          place_holder: 'Add Approvers',
          approval_types: %w(Submitted Closed),
          from_email_choices: [[1, 'support@local.com']],
          meta: { group: false }
        })
      end
    end

    it '#should return responder group' do
      allow(::Group).to receive(:responder_groups).and_return([])
      expect(itsm_ticket_configuration.send(:itsm_ticket_action_for, :add_responder_group)).to eq({
        name: :add_responder_group,
        value: 'Assign to Responder Group/s',
        domtype: :multiple_select,
        choices: [],
        unique_action: true
      })
    end

    it '#should return nil if action name not matched' do
      expect(itsm_ticket_configuration.send(:itsm_ticket_action_for, :testing_action_for)).to be_nil
    end
  end

  describe '#itsm_shared_entity_ticket_action_for' do
    it 'should raise error if department_list is not passed in options' do
      expect { itsm_ticket_configuration.send(:itsm_shared_entity_ticket_action_for, :department_id) }.to raise_error(NameError, /undefined local variable or method 'department_list'/)
    end

    it 'should return department action without msp_enabled?' do
      expect(itsm_ticket_configuration).to receive(:action_dep_hash).and_call_original
      expect(itsm_ticket_configuration.send(:itsm_shared_entity_ticket_action_for, :department_id, options: { department_list: %w(CSE IT) })).to eq({
        choices: %w(CSE IT),
        domtype: :dropdown,
        name: :department_id,
        unique_action: true,
        value: 'Set Department as'})
    end

    it 'should return department action with msp_enabled?' do
      expect_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      expect(itsm_ticket_configuration.send(:itsm_shared_entity_ticket_action_for, :department_id, options: { department_list: %w(CSE IT) })).to eq({
        choices: %w(CSE IT),
        domtype: :dropdown,
        name: :department_id,
        unique_action: true,
        value: 'Set Company as'
      })
    end

    it 'should return department action as autocomplete search' do
      expect_any_instance_of(Account).to receive(:department_search_enabled?).and_return(true)
      expect(itsm_ticket_configuration.send(:itsm_shared_entity_ticket_action_for, :department_id)).to eq({
        domtype: :autocomplete,
        name: :department_id,
        unique_action: true,
        value: 'Set Department as',
        data_url: '/search/autocomplete/departments'
      })
    end

    it 'should return share_ticket_with action' do
      expect(itsm_ticket_configuration.send(:itsm_shared_entity_ticket_action_for, :share_ticket_with, options: { add_sharer_choices: [1, 2, 3] })).to eq({
        choices: [1, 2, 3],
        domtype: :multiple_select,
        name: :share_ticket_with,
        unique_action: true,
        value: 'Share Ticket With'
      })
    end

    it 'should return send_email_to action' do
      expect(itsm_ticket_configuration.send(:itsm_shared_entity_ticket_action_for, :send_email_to, options: { send_email_to_choices: [1, 2, 3], reply_emails: [[1, 'support@local.com']] })).to eq({
        choices: [1, 2, 3],
        domtype: :email_select,
        from_email_choices: [[1, 'support@local.com']],
        name: :send_email_to,
        value: 'Send Email to'
      })
    end

    it '#should return nil if action name not matched' do
      expect(itsm_ticket_configuration.send(:itsm_shared_entity_ticket_action_for, :shared_entity_ticket_action_for)).to be_nil
    end
  end
end
