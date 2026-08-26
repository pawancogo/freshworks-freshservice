# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('spec/support/roles_helper.rb')

describe Helpdesk::TicketsController, type: :controller do
  include RolesHelper
  include AttachmentHelper
  include S3Helper

  setup :activate_authlogic

  context 'workspace tickets' do
    before do
      allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current


      if @account.roles.account_admin_role.blank?
        account_admin_role_params = Helpdesk::Roles::DEFAULT_CORE_ROLES[0]
        scopes = Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP.each_with_object({}) do |(permission, scope_id), scps|
          scps[permission] = scope_id if account_admin_role_params[1].include?(permission)
        end
        @account.roles.create(name: account_admin_role_params[0], default: true,
          privilege_list: account_admin_role_params[1], description: account_admin_role_params[2],
          modules_scope: scopes)
      end

      @account.ticket_fields.custom_content_fields.destroy_all
      @account.ticket_fields.all_custom_fields.destroy_all
      $redis_tickets.keys('HELPDESK_TICKET_FILTERS*').each { |key| $redis_tickets.del(key) }
      $redis_tickets.keys('HELPDESK_TICKET_ADJACENTS*').each { |key| $redis_tickets.del(key) }

      Helpdesk::TicketFieldWsMapping.where(account_id: @account.id)&.destroy_all
      Helpdesk::TicketField.where(account_id: @account.id, default: 1).each do |field|
        field.workspace_id = 1
        field.save
      end

      @account.workspaces.each do |workspace|
        Helpdesk::TicketField.where(account_id: @account.id).each do |field|
          mapping = Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: workspace.display_id)
          Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: workspace.display_id) unless mapping
        end
      end

      @incident_type = @account.ticket_types_from_cache.detect { |tt| tt.value == 'Incident' }
      @service_request_type = @account.ticket_types_from_cache.detect { |tt| tt.value == 'Service Request' }

      scopes = Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP.each_with_object({}) do |(permission, scope_id), scps|
        scps[permission] = scope_id if Helpdesk::Roles::ACCOUNT_ADMINISTRATOR.include?(permission)
      end
      @admin_role = create_role(privilege_list: Helpdesk::Roles::ACCOUNT_ADMINISTRATOR, modules_scope: scopes)

      gws = @account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
      ws_info = {
        workspace_info: [
          {workspace_id: gws.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}]}
        ]
      }
      @user = add_test_esm_agent(@account, ws_info.merge(role: @admin_role.id))
    end

    before do
      allow_any_instance_of(Workspace::Path::WebPath).to receive(:matches?).and_return(true)
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current
      log_in(@user)
      stub_s3_writes
      stub_attachment_virus_check
    end

    it 'incidents should be created as a service request when incidents are disabled' do
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([@service_request_type])
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(PriorityMatrix.find_by(account_id: @account.id))

      tsubject = Faker::Lorem.characters(number: 20)
      create_params = {
        helpdesk_ticket: {
          email: Faker::Internet.email,
          subject: tsubject,
          ticket_type: TicketConstants::INCIDENT,
          source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal],
          status: Ticket::TicketField::TicketStatus::OPEN,
          priority: '1',
          workspace_id: Workspace.primary_workspace.display_id,
          ticket_body_attributes: {'description_html' => "<p>#{Faker::Lorem.characters(number: 20)}</p>"}
        }
      }
      post :create, params: create_params

      expect(response.status).to be_eql(302)
      ticket = Workspace.primary_workspace.tickets.find_by(subject: tsubject)
      expect(ticket).to be_present
      expect(ticket.ticket_type).to be_eql('Service Request')
    end

    it 'incidents should be created as a incidents when incidents are enabled' do
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([@incident_type, @service_request_type])
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(PriorityMatrix.find_by(account_id: @account.id))

      tsubject = Faker::Lorem.characters(number: 20)
      create_params = {
        helpdesk_ticket: {
          email: Faker::Internet.email,
          subject: tsubject,
          ticket_type: TicketConstants::INCIDENT,
          source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal],
          status: Ticket::TicketField::TicketStatus::OPEN,
          priority: '1',
          workspace_id: Workspace.primary_workspace.display_id,
          ticket_body_attributes: {'description_html' => "<p>#{Faker::Lorem.characters(number: 20)}</p>"}
        }
      }
      post :create, params: create_params

      expect(response.status).to be_eql(302)
      ticket = Workspace.primary_workspace.tickets.find_by(subject: tsubject)
      expect(ticket).to be_present
      expect(ticket.ticket_type).to be_eql('Incident')
    end

    it 'Workflow events should not include Incident if Incidents are disabled' do
      test_instance = Object.new.extend(Va::WfAutomationDefinition)
      allow(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([@service_request_type])
      allow(test_instance).to receive(:current_account).and_return(@account)
      allow(test_instance).to receive(:module_type).and_return(:ticket)
      allow(test_instance).to receive(:msp_enabled?).and_return(false)

      res = test_instance.safe_send(:ticket_events_def).map(&:first)

      res.should include(:service_request)
      res.should_not include(:incident)
    end

    it 'Workflow events should include selected ticket types' do
      test_instance = Object.new.extend(Va::WfAutomationDefinition)
      allow(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
      case_type = @incident_type.deep_dup
      case_type.value = TicketConstants::CASE
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([@incident_type, case_type])
      allow(test_instance).to receive(:current_account).and_return(@account)
      allow(test_instance).to receive(:module_type).and_return(:ticket)
      allow(test_instance).to receive(:msp_enabled?).and_return(false)

      res = test_instance.safe_send(:ticket_events_def).map(&:first)

      res.should_not include(:service_request)
      res.should include(:incident)
      res.should include(:case)
    end

    it 'Workflow events should include selected ticket types for msp true' do
      test_instance = Object.new.extend(Va::WfAutomationDefinition)
      allow(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
      case_type = @incident_type.deep_dup
      case_type.value = TicketConstants::CASE
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([@incident_type, case_type])
      allow(test_instance).to receive(:current_account).and_return(@account)
      allow(test_instance).to receive(:module_type).and_return(:ticket)
      allow(test_instance).to receive(:msp_enabled?).and_return(true)

      res = test_instance.safe_send(:ticket_events_def).map(&:first)
      res.should_not include(:service_request)
      res.should include(:incident)
      res.should include(:department_id_value)
    end

    it 'EnableTicketTypeChoices should seed service request and incident for IT like workspaces' do
      test_instance = Workspace::EnableTicketTypeChoices.new(Workspace.primary_workspace, nil)
      type_field = test_instance.instance_variable_get('@ticket_type_field')

      allow(type_field).to receive(:picklist_values).and_return([@incident_type, @service_request_type])
      expect(Helpdesk::FieldChoiceWsMapping).to receive(:create).and_return(true)

      test_instance.perform
    end

    it 'EnableTicketTypeChoices should seed alert type for IT like workspaces if alert type exists' do
      test_instance = Workspace::EnableTicketTypeChoices.new(Workspace.primary_workspace, nil)
      type_field = test_instance.instance_variable_get('@ticket_type_field')

      alert_type = @incident_type.deep_dup
      alert_type.value = TicketConstants::ALERT

      allow(type_field).to receive(:picklist_values).and_return([@incident_type, @service_request_type, alert_type])
      expect(Helpdesk::FieldChoiceWsMapping).to receive(:create).and_return(true)

      test_instance.perform
    end

    it 'EnableTicketTypeChoices should seed selected request type for non IT like workspaces' do
      ws = Workspace.primary_workspace.deep_dup
      ws.template_type = Workspace::TEMPLATE_TYPE[:facilities]

      case_type = @incident_type.deep_dup
      case_type.value = TicketConstants::CASE

      test_instance = Workspace::EnableTicketTypeChoices.new(ws, TicketConstants::CASE)
      type_field = test_instance.instance_variable_get('@ticket_type_field')

      allow(type_field).to receive(:picklist_values).and_return([case_type])
      expect(Helpdesk::FieldChoiceWsMapping).to receive(:create).and_return(true)

      test_instance.perform
    end

    it 'logs error when seeding selected request type for non-IT workspace fails with validation errors' do
      ws = Workspace.primary_workspace.deep_dup
      ws.template_type = Workspace::TEMPLATE_TYPE[:facilities]

      case_type = @incident_type.deep_dup
      case_type.value = TicketConstants::CASE

      test_instance = Workspace::EnableTicketTypeChoices.new(ws, TicketConstants::CASE)
      type_field = test_instance.instance_variable_get('@ticket_type_field')

      allow(type_field).to receive(:picklist_values).and_return([case_type])

      mapping_double = instance_double(Helpdesk::FieldChoiceWsMapping, persisted?: false, errors: double(any?: true, full_messages: ['Invalid field']))
      allow(mapping_double).to receive(:attributes).and_return({ choice_options: 'bad' })

      allow(Helpdesk::FieldChoiceWsMapping).to receive(:create).and_return(mapping_double)

      expect(Rails.logger).to receive(:error).with(/Mapping creation failed: Invalid field/)

      test_instance.perform
    end

    it 'logs exception when seeding selected request type for non-IT workspace raises error' do
      ws = Workspace.primary_workspace.deep_dup
      ws.template_type = Workspace::TEMPLATE_TYPE[:facilities]

      case_type = @incident_type.deep_dup
      case_type.value = TicketConstants::CASE

      test_instance = Workspace::EnableTicketTypeChoices.new(ws, TicketConstants::CASE)
      type_field = test_instance.instance_variable_get('@ticket_type_field')

      allow(type_field).to receive(:picklist_values).and_return([case_type])

      allow(Helpdesk::FieldChoiceWsMapping).to receive(:create).and_raise(StandardError.new('DB down'))

      expect(Rails.logger).to receive(:error).with(/Exception during mapping creation: StandardError: DB down/)

      test_instance.perform
    end

    it 'logs error when seeding selected request type for non-IT workspace fails silently' do
      ws = Workspace.primary_workspace.deep_dup
      ws.template_type = Workspace::TEMPLATE_TYPE[:facilities]

      case_type = @incident_type.deep_dup
      case_type.value = TicketConstants::CASE

      test_instance = Workspace::EnableTicketTypeChoices.new(ws, TicketConstants::CASE)
      type_field = test_instance.instance_variable_get('@ticket_type_field')

      allow(type_field).to receive(:picklist_values).and_return([case_type])

      mapping_double = instance_double(Helpdesk::FieldChoiceWsMapping, persisted?: false, errors: double(any?: false))
      allow(mapping_double).to receive(:attributes).and_return({ choice_options: 'something' })

      allow(Helpdesk::FieldChoiceWsMapping).to receive(:create).and_return(mapping_double)

      expect(Rails.logger).to receive(:error).with(/Mapping not persisted but no validation errors found/)

      test_instance.perform
    end

    it 'Workflow Events should include Major Incident when the type exists' do
      mi_type = @incident_type.deep_dup
      mi_type.value = TicketConstants::MAJOR_INCIDENT

      allow_any_instance_of(Account).to receive(:ticket_types_from_cache).and_return([@incident_type, @service_request_type, mi_type])

      test_instance = Object.new.extend(Va::WfAutomationDefinition)
      allow(test_instance).to receive(:module_type).and_return(:ticket)
      res = test_instance.safe_send(:ticket_type_events)

      type = res.detect { |choice| choice[0] == TicketConstants::MAJOR_INCIDENT.parameterize('_').to_sym }
      expect(type).to be_present
    end

    it 'Global workspace should list all ticket types' do
      tf = @account.ticket_fields.detect { |f| f.name == 'ticket_type' }
      allow_any_instance_of(Helpdesk::TicketField).to receive(:enabled_choice_ids).and_return([@incident_type.display_id])
      allow_any_instance_of(Workspace).to receive(:ticket_fields_from_cache).and_return(@account.ticket_fields_from_cache)
      Workspace.primary_workspace.remove_instance_variable(:@ticket_types_from_cache) if Workspace.primary_workspace.instance_variable_defined?(:@ticket_types_from_cache)

      wtt = Workspace.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).ticket_types_from_cache

      expect(wtt.size).to be_eql(tf.level1_choices.size)
    end

    it 'Non global workspace should list only enabled ticket types' do
      allow_any_instance_of(Helpdesk::TicketField).to receive(:enabled_choice_ids).and_return([@incident_type.display_id])
      allow_any_instance_of(Workspace).to receive(:ticket_fields_from_cache).and_return(@account.ticket_fields_from_cache)
      Workspace.primary_workspace.remove_instance_variable(:@ticket_types_from_cache) if Workspace.primary_workspace.instance_variable_defined?(:@ticket_types_from_cache)

      wtt = Workspace.primary_workspace.ticket_types_from_cache

      expect(wtt.size).to be_eql(1)
      expect(wtt.first.id).to be_eql(@incident_type.id)
    end

    it 'Custom Object options should list workspace specific ticket types' do
      tf = @account.ticket_fields.detect { |f| f.field_type == 'default_ticket_type' }
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return([@incident_type, @service_request_type])
      allow_any_instance_of(Workspace).to receive(:active_ticket_fields_from_cache).and_return(@account.active_ticket_fields_from_cache)
      allow(Workspace).to receive(:current).and_return(Workspace.primary_workspace)

      test_instance = Object.new.extend(Itil::BusinessObject::Fields)
      params = {'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:ticket], 'field_id' => tf.id}
      res = test_instance.safe_send(:list_dd_choice, params)

      expect(res.size).to be_eql(2)
    end

    it 'Custom Object options should list problem field choices' do
      tf = @account.problem_fields.detect { |f| f.field_type == 'default_priority' }
      test_instance = Object.new.extend(Itil::BusinessObject::Fields)
      allow_any_instance_of(Workspace).to receive(:problem_fields_from_cache).and_return(@account.problem_fields_from_cache)
      allow(Workspace).to receive(:current).and_return(Workspace.primary_workspace)

      params = {'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:problem], 'field_id' => tf.id}
      res = test_instance.safe_send(:list_dd_choice, params)

      expect(res.size).to be_eql(tf.api_choices.size)
    end

    it 'Helpdesk::Email::EmailProcessingMethods#find_module_type_and_add_email should match request types' do
      test_instance = Object.new.extend(Helpdesk::Email::EmailProcessingMethods)
      allow_any_instance_of(Object).to receive(:params).and_return({})
      email_data_hash = {account: @account, from_email: {email: @agent.email}, to_email: {email: @agent.email},
        user: @agent, email_config: @account.primary_email_config,
        display_id_regex: Regexp.new("\\[#{@account.ticket_id_delimiter}#{TicketConstants.type_prefixes_for_regex}-([0-9]*)\\]", 'i'),
        can_be_added: true}
      allow_any_instance_of(Workspace).to receive(:default_email).and_return(@account.default_email)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(Workspace.primary_workspace)
      test_instance.instance_variable_set('@email_data_hash', email_data_hash)
      allow(test_instance).to receive(:add_email_to_ticket).and_return(nil)
      res = test_instance.find_module_type_and_add_email(@account.tickets.first.display_id, 'QUERY')

      expect(res).to be_present
    end

    it 'Helpdesk::Email::EmailProcessingMethods#find_module_type_and_add_email should not match invalid type' do
      test_instance = Object.new.extend(Helpdesk::Email::EmailProcessingMethods)
      res = test_instance.find_module_type_and_add_email(@account.tickets.first.display_id, 'INVALID')
      expect(res).not_to be_present
    end

    it 'Helpdesk::Email::EmailProcessingMethods#encoded_display_id_regex should have request types' do
      test_instance = Object.new.extend(Helpdesk::Email::EmailProcessingMethods)
      res = test_instance.safe_send(:encoded_display_id_regex, @account)
      expect(res.match('[#QUERY-1]')).to be_present
      expect(res.match('[#CASE-1]')).to be_present
      expect(res.match('[#ISSUE-1]')).to be_present
      expect(res.match('[#REQ-1]')).to be_present
    end

    it 'ServiceBot::Intents::StaticActionsIntent#fetch_specific_ticket should find request type tikcets' do
      ticket = @account.tickets.order('id').first
      test_instance = ServiceBot::Intents::StaticActionsIntent.new({query: "REQ-#{ticket.display_id}", intent_meta: {action: ''}})
      allow_any_instance_of(User).to receive(:agent?).and_return(false)
      allow_any_instance_of(User).to receive(:tickets).and_return(@account.tickets)
      res = test_instance.safe_send(:fetch_specific_ticket)
      expect(res.is_a?(Helpdesk::Ticket)).to be_present
      expect(res.id).to be_eql(ticket.id)
    end

    describe 'major incidents' do
      it 'should return major incident enabled workspace' do
        allow_any_instance_of(Helpdesk::TicketField).to receive(:enabled_choice_ids).and_return([@incident_type.display_id, @service_request_type.display_id])
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
        expect(Workspace.major_incident_enabled_workspaces.length).to eq(0)
      ensure
        @account.features.major_incident.destroy
      end

      it 'should return major incident disabled workspace' do
        allow_any_instance_of(Helpdesk::TicketField).to receive(:enabled_choice_ids).and_return([@incident_type.display_id, @service_request_type.display_id])
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
        expect(Workspace.major_incident_disabled_workspaces.length).to eq(1)
      ensure
        @account.features.major_incident.destroy
      end
    end
  end
end
