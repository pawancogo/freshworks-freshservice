# frozen_string_literal: false

require 'spec_helper'

describe Workflow::TicketSendEmailTransformer do
  include SendEmailTransformerHelper
  include TicketHelper
  include Itil::RequesterGroupHelper
  include DepartmentsTestHelper
  include Ticket::TicketFieldsTestHelper
  include Catalog::ItemHelper
  include GroupHelper

  attr_reader :account, :ticket, :agent, :lookup_field

  ENUM_RECEIPIENTS_INVERTED = Workflow::BaseSendEmailTransformer.const_get(:ENUM_RECEIPIENTS).invert

  before_all do
    @account = Account.fetch_by_id(@account.id).make_current
    @ticket = create_ticket
    @lookup_field = create_lookup_field
  end

  context 'send_email_to/cc/bcc flag enabled cases' do
    it 'should transform email_to act_hash with user placeholders / external emails to execution/presentable format' do
      user = add_new_user(account)
      external_email = Faker::Internet.email
      ticket.responder = agent
      ticket.save!
      allow(ticket).to receive(:cc_email).and_return(nil)
      act_hash = construct_act_hash(email_to: construct_email_hash(user_ids: [
        ENUM_RECEIPIENTS_INVERTED['department_head'],
        ENUM_RECEIPIENTS_INVERTED['event_performer'],
        ENUM_RECEIPIENTS_INVERTED['reply_cc'],
        ENUM_RECEIPIENTS_INVERTED['cc_emails'],
        user.id], external_emails: [external_email]))
      test_instance = described_class.new(act_hash, ticket, user, @ticket)
      email_data = test_instance.execution_format
      test_instance.safe_send(:resolve_external_emails, :email_to)
      expect(email_data[:email_to]).to eql([user.email, external_email])

      # presentable
      test_instance = described_class.new(act_hash, ticket, user, @ticket)
      email_data = test_instance.presentable_format
      expect(email_data[:init_data][:user_info][0][:id]).to eql(user.id)
    end

    it 'should transform email_to/email_cc act_hash with requester groups placeholders to execution format' do
      rg = add_requester_group(account)
      act_hash = construct_act_hash(
        email_to: construct_email_hash(user_ids: [
          ENUM_RECEIPIENTS_INVERTED['ticket_cc'],
          ENUM_RECEIPIENTS_INVERTED['requester'],
          ENUM_RECEIPIENTS_INVERTED['agent']
          ], rg_list: [rg.id, Faker::Number.number(digits: 2)]),
        email_cc: construct_email_hash
      )
      test_instance = described_class.new(act_hash, ticket, agent, @ticket)
      email_data = test_instance.execution_format
      expect((rg.requesters.collect(&:email) | [agent.email]) - email_data[:email_to]).to eql([])
      expect(email_data[:email_cc]).to eql([])
    end

    it 'should transform when email_to act_hash is a string' do
      act_hash = construct_act_hash_email_to_as_string(
        email_to: agent.id.to_s
      )
      test_instance = described_class.new(act_hash, ticket, agent, @ticket)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([agent.email])
    end

    it 'should transform email_to/email_cc act_hash with agent groups placeholders to execution format' do
      group = create_group_with_agents(account, agent_list: [@agent.id])
      act_hash = construct_act_hash(
        email_to: construct_email_hash(user_ids: [
          ENUM_RECEIPIENTS_INVERTED['ticket_cc'],
          ENUM_RECEIPIENTS_INVERTED['requester'],
          ENUM_RECEIPIENTS_INVERTED['agent']
          ], ag_list: [group.id, Faker::Number.number(digits: 2)]),
        email_cc: construct_email_hash
      )
      test_instance = described_class.new(act_hash, ticket, agent, @ticket)
      email_data = test_instance.execution_format
      expect((group.agents.collect(&:email) | [agent.email]) - email_data[:email_to]).to eql([])
      expect(email_data[:email_cc]).to eql([])
    end

    it 'should transform email_to/email_cc act_hash with department head / reporting manager placeholder to execution format' do
      # create user and make him as department head
      department = create_department
      department_head = add_new_user(account, department_head: true, department_users_attributes: { department_id: department.id })
      department.head = department_head
      department.save!

      # create user and make him as reporting manager for the logged in agent
      user = add_new_user(account)
      reporting_manager = add_new_user(account)
      agent.reporting_manager_id = reporting_manager.id
      agent.save!

      @ticket = create_ticket(department_id: department.id, requester_id: agent.id)

      act_hash = construct_act_hash(
        email_to: construct_email_hash(user_ids: [
          ENUM_RECEIPIENTS_INVERTED['department_head'],
          ENUM_RECEIPIENTS_INVERTED['reporting_manager'],
          ENUM_RECEIPIENTS_INVERTED['event_performer']
          ]),
        email_cc: construct_email_hash(user_ids: [user.id])
      )
      test_instance = described_class.new(act_hash, ticket, agent, @ticket)
      email_data = test_instance.execution_format
      expect([reporting_manager.email, department_head.email, agent.email] - email_data[:email_to]).to eql([])
      expect(email_data[:email_cc]).to eql([user.email])
    end

    it 'should transform email_to/email_cc act_hash with ticket_cc/reply_cc/cc_emails to execution format' do
      @ticket = create_ticket
      reply_emails = [Faker::Internet.email, Faker::Internet.email]
      tkt_cc = [Faker::Internet.email]
      cc_emails = [Faker::Internet.email, Faker::Internet.email, '']
      ticket.cc_email_hash[:reply_cc] = reply_emails
      ticket.cc_email_hash[:cc_emails] = cc_emails
      ticket.cc_email_hash[:tkt_cc] = tkt_cc
      ticket.update({ cc_email: ticket.cc_email_hash })
      act_hash = construct_act_hash(
        email_to: construct_email_hash(user_ids: [ENUM_RECEIPIENTS_INVERTED['event_performer']] ),
        email_cc: construct_email_hash(user_ids: [
          ENUM_RECEIPIENTS_INVERTED['ticket_cc'],
          ENUM_RECEIPIENTS_INVERTED['reply_cc'],
          ENUM_RECEIPIENTS_INVERTED['cc_emails']])
      )
      test_instance = described_class.new(act_hash, ticket, agent, @ticket)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([agent.email])
      cc_emails.delete('')
      expect((reply_emails | cc_emails | tkt_cc) - email_data[:email_cc]).to eql([])
    end

    it 'should transform email_to act_hash without requester/responder/rp_manager to execution format' do
      @ticket = create_ticket
      ticket.responder = nil
      allow(ticket).to receive(:actual_requester).and_return(nil)
      act_hash = construct_act_hash(
        email_to: construct_email_hash(user_ids: [
          ENUM_RECEIPIENTS_INVERTED['requester'],
          ENUM_RECEIPIENTS_INVERTED['reporting_manager'],
          ENUM_RECEIPIENTS_INVERTED['agent']] )
      )
      test_instance = Workflow::ModuleFactory.get_email_transformer(:ticket).new(act_hash, ticket, agent, @ticket)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([])
    end

    it 'should transform email_to act_hash with lookup v3 to execution format' do
      allow(ticket).to receive(:field_value).with(lookup_field.name, :id).and_return(agent.id)
      act_hash = construct_act_hash(
        email_to: construct_email_hash(lookup_data: [lookup_field.name])
      )
      test_instance = described_class.new(act_hash, ticket, agent, @ticket)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([agent.email])
    end

    it 'should transform email_to act_hash with sr lookup v3 to execution format' do
      category = create_service_category(nil, workspace_id: Workspace.current.display_id)
      service_item = create_service_item_with_lookup_fields(category.id, {workspace_id: Workspace.current.display_id })
      service_request = create_service_request({workspace_id: Workspace.current.display_id})
      req_item = create_catalog_requested_item(service_request.id, service_item.id, 0)
      field_name = Faker::Name.name
      allow_any_instance_of(Catalog::RequestedItem).to receive(:lookup_ids_hash).and_return(req_item.lookup_ids_hash.merge!({ field_name => agent.id}))
      act_hash = construct_act_hash(
        email_to: construct_email_hash(sr_lookup_fields: {
          service_item.id => [{ value: req_item.lookup_ids_hash.keys[0] }, {value: req_item.lookup_ids_hash.keys[1]}, { value: field_name}].as_json,
          Faker::Number.number(digits: 2) => []
        })
      )
      test_instance = described_class.new(act_hash, service_request, agent, @ticket)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([agent.email])
    end
  end

  context 'send_email_to/cc/bcc flag disabled cases' do
    it 'should transform email_to act_hash with lookup v1 to execution format' do
      allow(ticket).to receive(:field_value).with(lookup_field.name, :id).and_return(agent.id)
      act_hash = construct_act_hash.merge({
        email_from: Faker::Number.number(digits: 2),
        lookup_data: lookup_field.name
      })
      test_instance = described_class.new(act_hash, ticket, agent, @ticket)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([agent.email])
      expect(email_data[:email_config]).to be_nil
    end

    it 'should transform email_to act_hash with lookup v2 to execution format' do
      allow(ticket).to receive(:field_value).with(lookup_field.name, :id).and_return(nil)
      act_hash = construct_act_hash.merge({ lookup_data: [lookup_field.name] })
      test_instance = described_class.new(act_hash, ticket, agent, @ticket)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([])
    end

    it 'should initialize_email_options email_to act_hash with user_id v0' do
      act_hash = construct_act_hash(email_to: agent.id.to_s)
      test_instance = described_class.new(act_hash, ticket, agent, @ticket)
      test_instance.safe_send(:initialize_email_options)
    end

    it 'should transform email_to act_hash with sr lookup v2 to execution format' do
      category = create_service_category(nil, workspace_id: Workspace.current.display_id)
      service_item = create_service_item_with_lookup_fields(category.id, {workspace_id: Workspace.current.display_id })
      service_request = create_service_request({workspace_id: Workspace.current.display_id})
      create_catalog_requested_item(service_request.id, service_item.id, 0)
      act_hash = construct_act_hash.merge!(sr_lookup_fields: {})
      test_instance = described_class.new(act_hash, service_request, agent, @ticket)
      test_instance.safe_send(:handle_sr_lookup_data, :email_to)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([])
    end

    it 'should transform execution_format when deleted users configured in email_to' do
      user = add_new_user(account)
      user.deleted = true
      user.save

      @ticket = create_ticket(requester_id: agent.id)

      act_hash = construct_act_hash(
        email_to: construct_email_hash(user_ids: [user.id])
      )
      test_instance = described_class.new(act_hash, ticket, agent, @ticket)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([])
    end

    it 'should send email_to active users only when sr lookup resolves a mix of active and deactivated users' do
      active_user = add_new_user(account)
      inactive_user = add_new_user(account)
      inactive_user.deleted = true
      inactive_user.save(validate: false)

      email_to_hash = construct_email_hash(user_ids: [])
      email_to_hash['resolved_sr_lookup_fields'] = [inactive_user.id, active_user.id]

      service_request = create_service_request({ workspace_id: Workspace.current.display_id })
      act_hash = construct_act_hash(email_to: email_to_hash)
      test_instance = described_class.new(act_hash, service_request, agent, @ticket)
      # Without catalog items, handle_sr_lookup_data does not run — @receipients stays empty,
      # so fetch_users never loads records. Mirror production by pre-populating IDs that SR resolution would add.
      test_instance.instance_variable_set(:@receipients, [inactive_user.id, active_user.id])
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([active_user.email])
    end
  end
end
