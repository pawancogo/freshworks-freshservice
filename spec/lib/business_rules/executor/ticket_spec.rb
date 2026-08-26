# frozen_string_literal: true
require 'spec_helper'

RSpec.describe BusinessRules::Executor::Ticket do
  include TicketHelper
  include BusinessRuleHelper
  include Ticket::TicketFieldsSpecHelper
  include WorkloadHelper
  include WorkspaceHelper
  include Ticket::TicketFieldsTestHelper

  before_all do
    @ticket = create_ticket({
      status: ::Ticket::TicketField::TicketStatus::OPEN,
      urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:high],
      priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
      email: "test@freshservice.com"
    })
    @params = {
      helpdesk_ticket: {
        priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
        status: ::Ticket::TicketField::TicketStatus::OPEN,
        source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone],
        ticket_type: TicketConstants::INCIDENT,
        urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:high],
        impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low]
      },
      helpdesk: {tags: ''},
      controller: 'helpdesk/tickets',
      action: 'update_ticket_properties',
      bypass_mandatory: "false",
      id: @ticket.id
    }

    @ticket_br = create_business_rule({
      module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
      user_type: BusinessRules::Constants::USER_TYPE[:agent],
      rule_data: {action_data: {action: [{name: [:urgency], property: :mandate}]}, condition_data: {all: nil}}
    })

    @ticket_br_unmandate = create_business_rule({
      module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
      user_type: BusinessRules::Constants::USER_TYPE[:agent],
      rule_data: {action_data: {action: [{name: [:priority], property: :unmandate}]}, condition_data: {all: nil}}
    })

    @ticket_br_search_requester = create_business_rule({
      module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
      user_type: BusinessRules::Constants::USER_TYPE[:requester],
      rule_data: {action_data: {action: [{name: [:search_requester, :search_cc], property: :disable}]}, condition_data: {all: nil}}
    })

  end

  describe 'ticket BR execution - when form_type is edit_form', :without_clearing_requeststore do

    before_all do
      edit_rule_filter = {module_type: :ticket, form_type: :edit_form, user_type: :agent, rule_type: :both}
      @params_v2 = @params.dup
      @params_v2 = @params_v2.merge!({description: @ticket.description}.deep_stringify_keys!)
      @ticket_executor = BusinessRules::Executor::Ticket.new(
        @ticket,
        edit_rule_filter,
        @params_v2,
        :helpdesk_ticket,
        false,
        nil,
        {is_mobile: true}
      )
    end

    it 'should return an array of BR rules' do
      rule = {
        id: @ticket_br.id,
        actor: BusinessRules::Constants::USER_TYPE.key(@ticket_br.user_type),
        page: BusinessRules::Constants::FORM_TYPE.key(@ticket_br.form_type),
        condition: @ticket_br.condition_data,
        action: @ticket_br.action_data,
        reverse: @ticket_br.reversible?,
        validation: @ticket_br.validation?,
        item_id: @ticket_br.item_id
      }
      @ticket_executor.pre_process
      response = @ticket_executor.safe_send(:run_rules)
      expect(response).to include(rule)
    end

    it 'test disabled search requester rule not editable with toggle on' do
      edit_rule_filter = {module_type: :ticket, form_type: :new_form, user_type: :requester, rule_type: :both}
      @params_v2 = @params.dup
      @params_v2 = @params_v2.merge!({description: @ticket.description}.deep_stringify_keys!)
      @params_v2[:helpdesk_ticket]["email"] = "test@freshservice.com"

      allow(User.current).to receive(:email).and_return("test_edited@freshservice.com")
      @ticket_executor = BusinessRules::Executor::Ticket.new(
        @ticket,
        edit_rule_filter,
        @params_v2,
        :helpdesk_ticket,
        false,
        nil,
        {is_mobile: true}
      )
      @ticket_executor.safe_send(:execute)
      expect(@ticket.errors[:business_rules].first).to eq("Business Rules Violated - Requester cannot be edited")
    ensure
      @ticket.errors.clear
    end

    it 'test disabled search cc rule not editable with toggle on' do
      edit_rule_filter = {module_type: :ticket, form_type: :new_form, user_type: :requester, rule_type: :both}
      @params_v2 = @params.dup
      @params_v2 = @params_v2.merge!({description: @ticket.description}.deep_stringify_keys!)
      @params_v2["cc_emails"] = "testcc@freshservice.com"
      allow(User.current).to receive(:email).and_return("test@freshservice.com")

      @ticket_executor = BusinessRules::Executor::Ticket.new(
        @ticket,
        edit_rule_filter,
        @params_v2,
        :helpdesk_ticket,
        false,
        nil,
        {is_mobile: true}
      )
      @ticket_executor.safe_send(:execute)
      expect(@ticket.errors[:business_rules].first).to eq("Business Rules Violated - Search Requester in CC cannot be edited")
    ensure
      @ticket.errors.clear
    end

    it 'test disabled search cc rule not editable with toggle on in edit form' do
      edit_rule_filter = {module_type: :ticket, form_type: :edit_form, user_type: :requester, rule_type: :both}
      @params_v2 = @params.dup
      @params_v2 = @params_v2.merge!({description: @ticket.description}.deep_stringify_keys!)
      @params_v2['cc_email'] =  {}
      @params_v2[:helpdesk_ticket]['cc_email'] = { 'cc_emails': 'testcc_edited@freshservice.com' }
      allow(User.current).to receive(:email).and_return('test@freshservice.com')
      @ticket.cc_email = {'cc_emails': ['testcc@freshservice.com']}
      @ticket_executor = BusinessRules::Executor::Ticket.new(
        @ticket,
        edit_rule_filter,
        @params_v2,
        :helpdesk_ticket,
        false,
        nil,
        {is_mobile: true}
      )
      @ticket_executor.safe_send(:execute)
      expect(@ticket.errors[:business_rules].first).to eq("Business Rules Violated - Search Requester in CC cannot be edited")

      # When param cc_email is an array
      @params_v2[:helpdesk_ticket]['cc_email'] = { 'cc_emails': ['testcc_edited@freshservice.com'] }
      @ticket.cc_email = {'cc_emails': ['testcc@freshservice.com']}
      @ticket_executor = BusinessRules::Executor::Ticket.new(
        @ticket,
        edit_rule_filter,
        @params_v2,
        :helpdesk_ticket,
        false,
        nil,
        {is_mobile: true}
      )
      @ticket_executor.safe_send(:execute)
      expect(@ticket.errors[:business_rules].first).to eq("Business Rules Violated - Search Requester in CC cannot be edited")

      # When ticket's cc_email is nil
      @ticket.cc_email = nil
      @ticket_executor = BusinessRules::Executor::Ticket.new(
        @ticket,
        edit_rule_filter,
        @params_v2,
        :helpdesk_ticket,
        false,
        nil,
        {is_mobile: true}
      )
      @ticket_executor.safe_send(:execute)

      expect(@ticket.errors[:business_rules].first).to eq("Business Rules Violated - Search Requester in CC cannot be edited")

      @ticket.cc_email = {'cc_emails': nil}
      @ticket_executor = BusinessRules::Executor::Ticket.new(
        @ticket,
        edit_rule_filter,
        @params_v2,
        :helpdesk_ticket,
        false,
        nil,
        {is_mobile: true}
      )
      @ticket_executor.safe_send(:execute)

      expect(@ticket.errors[:business_rules].first).to eq("Business Rules Violated - Search Requester in CC cannot be edited")
    ensure
      @ticket.errors.clear
      @params_v2[:helpdesk_ticket].delete('cc_email')
    end

    it 'test disabled search cc rule when no cc email in ticket' do
      edit_rule_filter = {module_type: :ticket, form_type: :edit_form, user_type: :requester, rule_type: :both}
      @params_v2 = @params.dup
      @params_v2 = @params_v2.merge!({description: @ticket.description}.deep_stringify_keys!)
      allow(User.current).to receive(:email).and_return("test@freshservice.com")
      @ticket_executor = BusinessRules::Executor::Ticket.new(
        @ticket,
        edit_rule_filter,
        @params_v2,
        :helpdesk_ticket,
        false,
        nil,
        {is_mobile: true}
      )
      @ticket_executor.safe_send(:execute)
      expect(@ticket.errors[:business_rules]).to eq([])
    ensure
      @ticket.errors.clear
    end

    it 'should return field urgency mandatory as true' do
      response = @ticket_executor.safe_send(:execute)
      assert_equal response['urgency'][:mandatory], true
    end

    it 'should return field urgency mandatory as false' do
      edit_rule_filter = {module_type: :ticket, form_type: :edit_form, user_type: :agent, rule_type: :both}
      @params_v2 = @params_v2.merge!(bypass_mandatory: "true")
      @ticket_executor = BusinessRules::Executor::Ticket.new(
        @ticket,
        edit_rule_filter,
        @params_v2,
        :helpdesk_ticket,
        false,
        nil,
        {is_mobile: true}
      )
      response = @ticket_executor.safe_send(:execute)
      assert_equal response['urgency'][:mandatory], false
    end

    it 'should return field priority mandatory as false' do
      response = @ticket_executor.safe_send(:execute)
      assert_equal response['priority'][:mandatory], false
    end

    it 'should return an array of BR rules with wlm' do
      enable_workload_management
      rule = {
        id: @ticket_br.id,
        actor: BusinessRules::Constants::USER_TYPE.key(@ticket_br.user_type),
        page: BusinessRules::Constants::FORM_TYPE.key(@ticket_br.form_type),
        condition: @ticket_br.condition_data,
        action: @ticket_br.action_data,
        reverse: @ticket_br.reversible?,
        validation: @ticket_br.validation?,
        item_id: @ticket_br.item_id
      }
      @ticket_executor.pre_process
      response = @ticket_executor.safe_send(:run_rules)
      expect(response).to include(rule)
      disable_workload_management
    end

    it 'should return requester_portal? case' do
      response = @ticket_executor.safe_send(:requester_portal?)
      expect(response).to eq(false)
    end

    it 'should return attachment keys to grep' do
      response = @ticket_executor.safe_send(:attachment_keys_to_grep)
      expect(response.present?).to eq(true)
    end

    it 'should return field props' do
      response = @ticket_executor.safe_send(:load_field_props, 'status')
      expect(response.instance_of?(Helpdesk::TicketField)).to eq(true)
    end

    it 'should return attachment_present?' do
      response = @ticket_executor.safe_send(:attachment_present?, @params_v2)
      expect(response).to eq(false)
    end

    it 'should return ticket description - v2' do
      response = @ticket_executor.safe_send(:desc_v2_value)
      expect(response).to eq(@ticket.description)
    end
  end

  describe 'ticket BR execution - when form_type is new_form', :without_clearing_requeststore do

    before_all do
      new_rule_filter = {module_type: :ticket, form_type: :new_form, user_type: :agent, rule_type: :both}
      @params_v1 = @params.dup
      @params_v1 = @params_v1.merge!({ticket_body_attributes: {description: @ticket.description}}.deep_stringify_keys!)
      @ticket_executor = BusinessRules::Executor::Ticket.new(
        @ticket,
        new_rule_filter,
        @params_v1,
        nil,
        false,
        nil,
        {is_mobile: false}
      )
    end

    it 'should return an array of BR rules' do
      rule = {
        id: @ticket_br.id,
        actor: BusinessRules::Constants::USER_TYPE.key(@ticket_br.user_type),
        page: BusinessRules::Constants::FORM_TYPE.key(@ticket_br.form_type),
        condition: @ticket_br.condition_data,
        action: @ticket_br.action_data,
        reverse: @ticket_br.reversible?,
        validation: @ticket_br.validation?,
        item_id: @ticket_br.item_id
      }
      @ticket_executor.pre_process
      response = @ticket_executor.safe_send(:run_rules)
      expect(response).to include(rule)
    end

    it 'should return ticket description - v1' do
      response = @ticket_executor.safe_send(:desc_v1_value)
      expect(response).to eq(@ticket.description)
    end

    it 'should set requester id' do
      requester_id = @ticket_executor.instance_variable_get(:@entity).requester_id
      requester_email = @account.users.find_by(id: requester_id).email
      allow(@ticket).to receive(:email).and_return(requester_email)
      @ticket_executor.instance_variable_set(:@entity, @ticket)
      response = @ticket_executor.safe_send(:set_requester_id)
      expect(response).to eq(requester_id)
    end
  end

  describe 'ticket BR execution - with section fields', :without_clearing_requeststore do
    before_all do
      @params_v1 = @params.dup
      @ticket_field = create_section_field
      field_choices = @ticket_field.picklist_values.map(&:value)
      @tkt_with_custom_fld = create_ticket({
        status: ::Ticket::TicketField::TicketStatus::OPEN,
        urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:high],
        priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
        custom_field: { @ticket_field.name => field_choices.first }
      })
      @section = @ticket_field.reload.sections.first
      section_field_id = @section.section_fields.first.base_field_id
      @section_field = @account.ticket_fields.find(section_field_id)
      @ticket_executor = BusinessRules::Executor::Ticket.new(
        @tkt_with_custom_fld,
        {module_type: :ticket, form_type: :new_form, user_type: :agent, rule_type: :both},
        @params_v1,
        nil,
        false,
        nil,
        {is_mobile: false}
      )
    end

    it 'should pre process section fields' do
      field_state = {custom_field: {section: @section.id, section_details: {@tkt_with_custom_fld.custom_field => [@section_field.name]}}, @section_field.name => {visible: false}}
      @ticket_executor.instance_variable_set(:@required_field_state, field_state)
      @ticket_executor.safe_send(:pre_process_section_fields)
      response = @ticket_executor.instance_variable_get(:@required_field_state)
      expect(response).to eq(field_state)
    end
  end

  describe 'Ticket BR Execution - With Global Custom Text Field Mandatory', :without_clearing_requeststore do
    before_all do
      @account.features.priority_matrix.destroy
      @params_v1 = @params.dup
      @text_field = create_custom_field('gl_text_field', 'text', { workspace_id: 1 })

      @field_state = { @text_field.name => { mandatory: true } }

      @tkt_without_text_field_value = create_ticket({
        status: ::Ticket::TicketField::TicketStatus::OPEN,
        urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:high],
        priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
        custom_field: { @text_field.name => '' }
      })
      @tkt_with_text_field_value = create_ticket({
        status: ::Ticket::TicketField::TicketStatus::OPEN,
        urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:high],
        priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
        custom_field: { @text_field.name => 'saved data' }
      })

      @ticket_executor1 = BusinessRules::Executor::Ticket.new(
        @tkt_without_text_field_value,
        { module_type: :ticket, form_type: :edit_form, user_type: :agent, rule_type: :both },
        @params_v1,
        nil,
        false,
        nil,
        { is_mobile: false }
      )
      @ticket_executor2 = BusinessRules::Executor::Ticket.new(
        @tkt_with_text_field_value,
        { module_type: :ticket, form_type: :edit_form, user_type: :agent, rule_type: :both },
        @params_v1,
        nil,
        false,
        nil,
        { is_mobile: false }
      )
    end

    it 'Ticket without text field value should have a validation error when both saved and unsaved ticket field data are absent' do
      @ticket_executor1.instance_variable_set(:@required_field_state, @field_state)
      @ticket_executor1.safe_send(:validate)
      br_error = @ticket_executor1.instance_variable_get(:@current_entity).errors[:business_rules][0]
      assert_equal br_error, "Business Rules Violated - #{@text_field.name.split("_#{@account.id}")[0]} is required"
    end

    it 'Ticket without text field value should not have a validation error when unsaved ticket field data is present' do
      @ticket_executor1.instance_variable_get(:@entity).custom_field[@text_field.name] = 'unsaved data'
      @ticket_executor1.instance_variable_set(:@required_field_state, @field_state)
      @ticket_executor1.safe_send(:validate)
      br_error = @ticket_executor2.instance_variable_get(:@current_entity).errors[:business_rules][0]
      assert_equal br_error, nil
    end

    it 'Ticket with text field value should not have a validation error' do
      @ticket_executor2.instance_variable_set(:@required_field_state, @field_state)
      @ticket_executor2.safe_send(:validate)
      br_error = @ticket_executor2.instance_variable_get(:@current_entity).errors[:business_rules][0]
      assert_equal br_error, nil
    end
  end

  describe 'test helper methods' do
    context 'action_based_br_validations' do
      context 'for action field with options set' do
        let(:options) { { br_action_explicit_verify: 'add_child_ticket' } }
        let(:executor) { described_class.new(@ticket, {}, {}, nil, false, nil, options) }
        it 'returns true' do
          expect(executor.send(:action_based_br_validation?, 'add_child_ticket')).to eq(true)
        end

        it 'value_changed? check returns false' do
          expect(executor.send(:value_changed?, 'add_child_ticket', '', {})).to eq(false)
        end
      end

      context 'for action field without options set' do
        let(:executor) { described_class.new(@ticket, {}, {}, nil, false, nil, {}) }
        it 'returns nil' do
          expect(executor.send(:action_based_br_validation?, 'add_child_ticket')).to eq(nil)
        end
      end

      context 'for move action with current action set' do
        let(:options) { { current_action: :move_ws } }
        let(:executor) { described_class.new(@ticket, {}, {}, nil, false, nil, options) }
        it 'returns true' do
          expect(executor.send(:action_based_br_validation?, 'move_entity_ws')).to eq(true)
        end
      end

      context 'action_based_br_validations execution for not an action field' do
        let(:executor) { described_class.new(@ticket, {}, {}, nil, false, nil, {}) }

        it 'returns false' do
          expect(executor.send(:action_based_br_validation?, 'some_other_action')).to eq(false)
        end
      end
    end
  end

  describe 'Ticket BR execution - move form action' do
    let(:global_ws_id) { 1 }
    let(:secondary_ws_id) { 3 }
    def create_move_ticket_br(workspace_id)
      create_business_rule({
                             module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
                             user_type: BusinessRules::Constants::USER_TYPE[:agent],
                             form_type: BusinessRules::Constants::FORM_TYPE[:edit_form],
                             rule_data: { action_data: { action: [{ name: ["group_id"], property: :mandate, execute_on: { "group_id": ["move"] } }] }, condition_data: { all: nil } },
                             flags: 8,
                             workspace_id: workspace_id
                           })
    end

    def initialize_ticket_executor_with_move_actions(workspace_id, options = {})
      BusinessRules::Executor::Ticket.new(
        @ticket,
        { user_type: :agent, module_type: :ticket, form_type: :edit_form, rule_type: :both },
        { workspace_id: workspace_id },
        nil,
        false,
        nil,
        options
      )
    end
    before do
      allow(Account).to(receive(:current).and_return(Account.first))
      @move_ticket_br_global_ws = create_move_ticket_br(global_ws_id)
      @ticket_executor = initialize_ticket_executor_with_move_actions(2, { current_action: :move_ws })
    end

    context 'fetch business rules for move form action' do
      it 'fetches move form related rules to execute' do
        rule_list = @ticket_executor.instance_variable_get(:@rule_list)
        expect(rule_list.any? { |rule| rule[:id] == @move_ticket_br_global_ws.id }).to be(true)
      end

      it 'returns BR from both global and local ws' do
        move_ticket_br_secondary_ws = create_move_ticket_br(secondary_ws_id)
        ticket_executor = initialize_ticket_executor_with_move_actions(secondary_ws_id, { current_action: :move_ws })
        rule_list = ticket_executor.instance_variable_get(:@rule_list)
        expect(rule_list.any? { |rule| [@move_ticket_br_global_ws.id, move_ticket_br_secondary_ws.id].include?(rule[:id]) }).to be(true)
      end

    end

    describe '#field_valid_for_action?' do
      let(:options) { { current_action: :move_ws } }
      let(:entity) { create_ticket(workspace_id: 1) }
      let(:instance) { BusinessRules::Executor::Ticket.new(entity, { }, { workspace_id: 2 }, nil, false, nil, options) }

      context 'when execute_on contains move and current_action is move' do
        it 'returns true if field is in move fields' do
          action = { 'execute_on' => { 'field_name' => ['move'] } }
          result = instance.send(:field_valid_for_action?, 'field_name', action, BusinessRules::Constants::MOVE_FORM_ACTION)
          expect(result).to eq(true)
        end
      end

      context 'when execute_on contains default and current_action is move' do
        it 'returns false if field is not in move fields' do
          action = { 'execute_on' => { 'field_name' => ['default'] } }
          result = instance.send(:field_valid_for_action?, 'field_name', action, BusinessRules::Constants::MOVE_FORM_ACTION)
          expect(result).to eq(false)
        end
      end

      context 'when execute_on contains default and current_action is default' do
        it 'returns true if field supports default action' do
          action = { 'execute_on' => { 'field_name' => ['default'] } }
          result = instance.send(:field_valid_for_action?, 'field_name', action, BusinessRules::Constants::DEFAULT_FORM_ACTION)
          expect(result).to eq(true)
        end
      end

      context 'when field is move_entity_ws with empty execute_on and current_action is move' do
        it 'returns true (special case for move_entity_ws)' do
          action = { 'execute_on' => {} }
          result = instance.send(:field_valid_for_action?, 'move_entity_ws', action, BusinessRules::Constants::MOVE_FORM_ACTION)
          expect(result).to eq(true)
        end
      end

      context 'when field is move_entity_ws with empty execute_on and current_action is default' do
        it 'returns false (special case only applies to move action)' do
          action = { 'execute_on' => {} }
          result = instance.send(:field_valid_for_action?, 'move_entity_ws', action, BusinessRules::Constants::DEFAULT_FORM_ACTION)
          expect(result).to eq(false)
        end
      end

      context 'when execute_on is empty for regular field' do
        it 'returns false' do
          action = { 'execute_on' => {} }
          result = instance.send(:field_valid_for_action?, 'field_name', action, BusinessRules::Constants::MOVE_FORM_ACTION)
          expect(result).to eq(false)
        end
      end

      context 'when execute_on contains both move and default' do
        it 'returns true for move action' do
          action = { 'execute_on' => { 'field_name' => %w[move default] } }
          result = instance.send(:field_valid_for_action?, 'field_name', action, BusinessRules::Constants::MOVE_FORM_ACTION)
          expect(result).to eq(true)
        end

        it 'returns true for default action' do
          action = { 'execute_on' => { 'field_name' => %w[move default] } }
          result = instance.send(:field_valid_for_action?, 'field_name', action, BusinessRules::Constants::DEFAULT_FORM_ACTION)
          expect(result).to eq(true)
        end
      end

      context 'when execute_on does not contain the current_action' do
        it 'returns false for unsupported action' do
          action = { 'execute_on' => { 'field_name' => ['move'] } }
          result = instance.send(:field_valid_for_action?, 'field_name', action, 'some_other_action')
          expect(result).to eq(false)
        end
      end
    end
  end
end
