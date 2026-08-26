# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ComplexForm::Incident do
  include WorkspaceHelper
  include Ticket::TicketFieldsSpecHelper
  include TicketHelper
  include ::IntegrationsHelper
  TICKET_FIELDS_LIST = %w[requester status subject category]
  before { @agent.make_current }
  describe '#complex?' do
    context 'when complex form key is not set' do
      it 'calculates virtual agent complex key' do
        slack_app = double('Integrations::InstalledApplication', configs: {'inputs' => {'mandate_business_rules' => true}})
        allow(Account.current).to receive(:installed_app_data).with(:service_bot_slack).and_return(slack_app)
        add_new_user(@account).make_current
        ServiceBot::ComplexForm::Incident.new(params: {channel: nil}).clear_cache

        complex_form_key = ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:complex_form_key)
        expect(BaseRedis.key_exists?(complex_form_key)).to eq(false)
        ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).complex?

        expect(BaseRedis.key_exists?(complex_form_key)).to eq(true)
      end
    end

    context 'when complex form key is set' do
      it 'returns the complex form key value' do
        slack_app = double('Integrations::InstalledApplication', configs: {'inputs' => {'mandate_business_rules' => true}})
        allow(Account.current).to receive(:installed_app_data).with(:service_bot_slack).and_return(slack_app)
        add_new_user(@account).make_current
        ServiceBot::ComplexForm::Incident.new(params: {channel: nil}).clear_cache
        ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).complex?
        ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).complex? # call it twice

        complex_form_key = ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:complex_form_key)
        expect(BaseRedis.key_exists?(complex_form_key)).to eq(true)

      end
    end

    context 'when ticket field limit is not exceeded' do
      it 'returns false' do
        # stub
        allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return(Account.current.ticket_fields.where('name in (?)', TICKET_FIELDS_LIST).to_a)
        # stub
        expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:fields_limit_exceeded?)).to eq(false)
      end
    end
    context 'when complex fields are not present' do
      it 'returns false' do
        # stub
        allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return(Account.current.ticket_fields.where('name in (?)', TICKET_FIELDS_LIST).to_a)
        # stub
        expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:complex_fields_present?)).to eq(false)
      end
    end
    context 'when complex fields are present' do
      it 'returns true' do
        # stub
        allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return(Account.current.ticket_fields.where('name in (?)', TICKET_FIELDS_LIST).to_a)
        # stub
        expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :msteams}).send(:complex_fields_present?)).to eq(true)
      end
    end
    describe 'ESM ticket VA' do

      before_all do
        @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @primary_ws = Workspace.primary_workspace
      end

      it "should go have primary workspace fields" do
        ServiceBot::IncidentFields.new(requester_scope: false).call
      end

      it "should go have account fields" do
        ServiceBot::IncidentFields.new(requester_scope: false).call
      end

      it 'should return complex form true' do
        slack_app = double('Integrations::InstalledApplication', configs: {'inputs' => {'mandate_business_rules' => true}})
        allow(Account.current).to receive(:installed_app_data).with(:service_bot_slack).and_return(slack_app)
        Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
        allow_any_instance_of(Account).to receive(:esm_enahancements_enabled?).and_return(true)
        ServiceBot::ComplexForm::Incident.new(params: {channel: nil}).clear_cache
        complex_form_key = ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:complex_form_key)
        expect(BaseRedis.key_exists?(complex_form_key)).to eq(false)
        ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).complex?
        expect(BaseRedis.key_exists?(complex_form_key)).to eq(true)
      end

      context 'when channel type is slack and user is an agent' do
        it 'return agent_key with workspace_id' do
          @agent.make_current
          @primary_ws.make_current
          incident_obj = ServiceBot::ComplexForm::Incident.new(params: {channel: :slack})
          expect(incident_obj.send(:complex_form_key)).to eq("SLACK_COMPLEX_INCIDENT_FORM:#{@account.id}:#{Workspace.current.display_id}")
        end
      end

      context 'when channel type is slack and user is an requester' do
        it 'return requester_key with workspace_id' do
          add_new_user(@account).make_current
          @primary_ws.make_current
          incident_obj = ServiceBot::ComplexForm::Incident.new(params: {channel: :slack})
          expect(incident_obj.send(:complex_form_key)).to eq("SLACK_COMPLEX_PORTAL_INCIDENT_FORM:#{@account.id}:#{Workspace.current.display_id}")
        end
      end

      context 'when channel type is slack and 4 ticket fields are added' do
        it 'return fields limit exceeded false' do
          @agent.make_current
          allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return(Account.current.ticket_fields.where('name in (?)', TICKET_FIELDS_LIST).to_a)
          ServiceBot::ComplexForm::Incident.new(params: {channel: nil}).clear_cache
          expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:fields_limit_exceeded?)).to be false
        end
      end

      context 'when channel type is slack and 20 ticket fields are added' do
        it 'return fields limit exceeded true' do
          @agent.make_current
          @primary_ws.make_current
          ticket_fields = []
          15.times do
            ticket_fields << create_custom_text_field
          end
          ticket_section_field = create_custom_dropdown_field_and_add_section
          ticket_text_field_number = create_custom_field_ticket('cf_' + Faker::Lorem.characters(number: 10), :number, { required: true })
          link_custom_field_to_section_field(ticket_section_field, ticket_text_field_number)
          ticket_section_field.reload
          ticket_fields << ticket_section_field
          allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return(ticket_fields + Account.current.ticket_fields.where('name in (?)', TICKET_FIELDS_LIST).to_a)
          ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).clear_cache
          expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:section_fields_size)).to eq(1)
          expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:nested_field_size)).to eq(2)
          expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:fields_limit_exceeded?)).to be true
        end
      end

      context 'when channel type is slack and custom drop down field is present' do
        context 'when required section fields are added for the section' do
          it 'return section fields size as 1' do
            begin
              @agent.make_current
              ticket_section_field = create_custom_dropdown_field_and_add_section
              ticket_text_field_number = create_custom_field_ticket('cf_' + Faker::Lorem.characters(number: 10), :number, { required: true })
              link_custom_field_to_section_field(ticket_section_field, ticket_text_field_number)
              ticket_section_field.reload
              allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_section_field])
              expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:section_fields_size)).to eq(1)
            ensure
              ticket_section_field.destroy
              ticket_text_field_number.destroy
            end
          end
        end

        context 'when non mandatory section fields are added for the section' do
          it 'return section fields size as 0' do
            begin
              add_new_user(@account).make_current
              ticket_section_field = create_custom_dropdown_field_and_add_section
              ticket_text_field_number = create_custom_field_ticket('cf_' + Faker::Lorem.characters(number: 10), :number)
              link_custom_field_to_section_field(ticket_section_field, ticket_text_field_number)
              ticket_section_field.reload
              allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_section_field])
              expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:section_fields_size)).to eq(0)
            ensure
              ticket_section_field.destroy
              ticket_text_field_number.destroy
            end
          end
        end
      end

      context 'when multi workspace mode is enabled' do
        it 'returns workspace field size equal to 1' do
          begin
            @agent.make_current
            ticket_fields = @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
            allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_fields])
            expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:workspace_field_size)).to eq(1)
          ensure
            ticket_fields.destroy
          end
        end
      end

      context 'when mutli select dropdown field is present' do
        it 'returns complex field as false' do
          begin
            @agent.make_current
            ticket_field = create_multiselect_dropdown_field
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_field])
            expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:complex_field?, ticket_field)).to be false
          ensure
            ticket_field.destroy
          end
        end
      end

      context 'when dropdown field is present in section fields and choices present is less than 100' do
        it 'returns dropdown limit exceeded as false' do
          begin
            @agent.make_current
            @primary_ws.make_current
            ticket_section_field = create_custom_dropdown_field_and_add_section
            ticket_dropdown_field = create_dropdown_field
            link_custom_field_to_section_field(ticket_section_field, ticket_dropdown_field)
            ticket_section_field.reload
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_section_field])
            expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:section_fields_dropdown_limit_exceeded?, ticket_section_field)).to be false
          ensure
            ticket_section_field.destroy
            ticket_dropdown_field.destroy
          end
        end
      end

      context 'when dropdown field is present in section fields and choices present is more than 100' do
        it 'returns dropdown limit exceeded as true' do
          begin
            add_new_user(@account).make_current
            @primary_ws.make_current
            ticket_section_field = create_custom_dropdown_field_and_add_section
            ticket_dropdown_field = create_dropdown_field({ choices: (1..105).to_a })
            link_custom_field_to_section_field(ticket_section_field, ticket_dropdown_field)
            ticket_section_field.reload
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_section_field])
            expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:section_fields_dropdown_limit_exceeded?, ticket_section_field)).to be true
          ensure
            ticket_section_field.destroy
            ticket_dropdown_field.destroy
          end
        end
      end

      context 'when content field is present in section fields and user is requester' do
        it 'returns complex section fields as true when editable_in_portal is true' do
          begin
            add_new_user(@account).make_current
            @primary_ws.make_current
            ticket_section_field = create_custom_dropdown_field_and_add_section
            content_field = create_content_field
            link_custom_field_to_section_field(ticket_section_field, content_field)
            ticket_section_field.reload
            allow_any_instance_of(User).to receive(:customer?).and_return(true)
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_section_field])
            expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:section_fields_complex_field_present?, ticket_section_field)).to be true
          ensure
            ticket_section_field.destroy
            content_field.destroy
          end
        end
      end

      context 'when content field is present in section fields and user is agent' do
        it 'returns complex section fields as true when visible_to_agents is true' do
          begin
            @agent.make_current
            @primary_ws.make_current
            ticket_section_field = create_custom_dropdown_field_and_add_section
            field_alias = "#{Faker::Lorem.characters(number: 7)}_#{@account.id}"
            content_field = FactoryBot.build(:ticket_field, account_id: @account.id,
                                              name: field_alias, field_type: 'custom_content', required: false, visible_in_portal: true,
                                              flexifield_def_entry_id: nil, editable_in_portal: true, required_in_portal: false,
                                              field_options: { visible_to_agents: true, content_details: "This is a content field #{field_alias}" })
            content_field.save
            link_custom_field_to_section_field(ticket_section_field, content_field)
            ticket_section_field.reload
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_section_field])
            expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:section_fields_complex_field_present?, ticket_section_field)).to be true
          ensure
            ticket_section_field.destroy
            content_field.destroy
          end
        end
      end

      context 'when content field is present in section fields, visible_to_agents is true and user is agent' do
        it 'returns complex_fields_present? as true' do
          begin
            @agent.make_current
            @primary_ws.make_current
            ticket_section_field = create_custom_dropdown_field_and_add_section
            field_alias = "#{Faker::Lorem.characters(number: 7)}_#{@account.id}"
            content_field = FactoryBot.build(:ticket_field, account_id: @account.id,
                                              name: field_alias, field_type: 'custom_content', required: false, visible_in_portal: true,
                                              flexifield_def_entry_id: nil, editable_in_portal: true, required_in_portal: false,
                                              field_options: { visible_to_agents: true, content_details: "This is a content field #{field_alias}" })
            content_field.save
            link_custom_field_to_section_field(ticket_section_field, content_field)
            ticket_section_field.reload
            allow_any_instance_of(User).to receive(:customer?).and_return(true)
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_section_field])
            expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:complex_fields_present?)).to be true
          ensure
            ticket_section_field.destroy
            content_field.destroy
          end
        end

        context 'when account is in single workspace mode' do
          it 'return workspace field size equal to 0' do
            begin
              @agent.make_current

              ticket_fields = @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
              allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
              allow(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_fields])
              expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:workspace_field_size)).to eq(0)
            ensure
              ticket_fields.destroy
            end
          end
        end

        context 'when channel type is slack and 1 ticket fields are added' do
          it 'return fields limit exceeded true' do
            @agent.make_current
            @primary_ws.make_current
            ticket_fields = []
            ticket_section_field = create_custom_dropdown_field_and_add_section
            ticket_text_field_number = create_custom_field_ticket('cf_' + Faker::Lorem.characters(number: 10), :number, { required: true })
            link_custom_field_to_section_field(ticket_section_field, ticket_text_field_number)
            ticket_section_field.reload
            ticket_fields << ticket_section_field
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_section_field])
            allow_any_instance_of(Helpdesk::TicketField).to receive(:field_type).and_return("nested_field")
            allow_any_instance_of(Helpdesk::TicketField).to receive(:has_section?).and_return(true)
            allow_any_instance_of(Helpdesk::TicketField).to receive(:nested_ticket_fields).and_return([1])
            ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).clear_cache
            expect(ServiceBot::ComplexForm::Incident.new(params: {channel: :slack}).send(:section_fields_size)).to eq(2)
          end
        end
      end
    end

    context 'when esm_enhancements_enabled? is enabled' do
      before do
        @primary_ws = Workspace.primary_workspace
      end

      context 'when channel type is msteams and user is an agent' do
        it 'return agent_key with workspace_id' do
          allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
          @agent.make_current
          @primary_ws.make_current
          incident_obj = ServiceBot::ComplexForm::Incident.new(params: {channel: :msteams})
          expect(incident_obj.send(:complex_form_key)).to eq("COMPLEX_INCIDENT_FORM:#{@account.id}:#{Workspace.current.display_id}")
        end
      end

      context 'when channel type is msteams and user is an requester' do
        it 'return requester_key with workspace_id' do
          allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
          add_new_user(@account).make_current
          @primary_ws.make_current
          incident_obj = ServiceBot::ComplexForm::Incident.new(params: {channel: :msteams})
          expect(incident_obj.send(:complex_form_key)).to eq("COMPLEX_PORTAL_INCIDENT_FORM:#{@account.id}:#{Workspace.current.display_id}")
        end
      end
    end

    context 'when channel type is msteams and account is V1' do
      before do
        allow_any_instance_of(Account).to receive(:servicebot_msteams_esm_workspaces?).and_return(true)
        allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(false)
        @primary_ws = Workspace.primary_workspace
      end

      context 'when account is ESM enabled' do
        it 'return ticket fields from the primary workspace' do
          @agent.make_current
          @primary_ws.make_current
          text_field = @account.ticket_fields.create(name: 'custom text', label: 'text field', label_in_portal: 'text field', description: 'text field', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
          workspace = @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)

          allow_any_instance_of(Workspace).to receive(:multi_workspace_mode?).and_return(true)
          allow_any_instance_of(Workspace).to receive(:active_ticket_fields_from_cache).and_return([text_field, workspace])
          incident_obj = ServiceBot::ComplexForm::Incident.new(params: {channel: :msteams})
          expect(incident_obj.send(:incident_fields)).to eq([text_field, workspace])
        end
      end
    end

    context 'when current workspace is set' do
      it 'returns current workspace ticket fields' do
        @agent.make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.destroy_all
        custom_number_field = create_custom_field_ticket('cf_' + Faker::Lorem.characters(number: 10), :number, { required: true, workspace_id: Workspace.current.id })
        custom_checkbox_field = create_custom_field_ticket('cf_' + Faker::Lorem.characters(number: 10), :checkbox, { required: true, workspace_id: Workspace.current.id })
        allow_any_instance_of(Workspace).to receive(:active_ticket_fields_from_cache).and_return([custom_number_field, custom_checkbox_field])
        incident_obj = ServiceBot::ComplexForm::Incident.new(params: {channel: :slack})
        expect(incident_obj.send(:incident_fields)).to eq([custom_number_field, custom_checkbox_field])
      end
    end

    context 'when current workspace is not set' do
      it 'returns primary workspace ticket fields' do
        @agent.make_current
        @account.clear_ticket_fields_from_cache
        @account.ticket_fields.destroy_all
        custom_field = create_custom_field_ticket('cf_' + Faker::Lorem.characters(number: 10), :number, { required: true, workspace_id: Workspace.current.id })
        allow_any_instance_of(Workspace).to receive(:active_ticket_fields_from_cache).and_return([custom_field])
        incident_obj = ServiceBot::ComplexForm::Incident.new(params: {channel: :slack})
        expect(incident_obj.send(:incident_fields)).to eq([custom_field])
      end
    end
  end

  describe '#business_rules_supported?', account_mode: :msp do
    before(:each) do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Integrations::IntegratedResource).to receive(:marketplace_app_create).and_return(:true)
    end

    before do
      business_rules_double = double('business_rules')
      allow(business_rules_double).to receive(:ticket_rules_count).and_return(5)
      allow_any_instance_of(Account).to receive(:business_rules).and_return(business_rules_double)
      allow_any_instance_of(Account).to receive(:business_rules_enabled?).and_return(true)
    end

    context 'when channel is msteams' do
      let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
      let!(:installed_app) do
        create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
      end
      let!(:integrated_resource) do
        create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: tenant_id, local_integratable_id: 1, local_integratable_type: 'MSTEAMS', account_id: @account.id, config_data: { inputs: { msteams_setup_completed: true, mandate_business_rules: true, version: 'V7', channel_id: 1234, tenant_id: tenant_id } } })
      end

      it 'checks mandate_business_rules for msteams channel with tenant_id and returns true when all conditions are met' do
        incident_obj = ServiceBot::ComplexForm::Incident.new(params: { channel: :msteams, tenant_id: tenant_id })
        expect(incident_obj.send(:business_rules_supported?)).to eq(true)
      end
    end
  end
end
