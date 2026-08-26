# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Services::RaiseIncident do
  include Ticket::TicketFieldsSpecHelper
  include WorkspacesHelper
  include TicketHelper
  include WorkspaceHelper
  include ClientHelper

  # rubocop:disable all
  context '#validator' do
    let(:requester) { add_new_user(@account) }

    before do
      @agent.make_current
    end

    it 'validates the presence of requester' do
      payload = { subject: 'Test', description: 'printer issues' }
      raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
      expect(raise_incident.valid?).to be false
      expect(raise_incident.all_errors.full_messages.include?('Requester This field is required')).to be true
    end

    it 'sanitizes input params' do
      payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id }
      raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
      # stub
      allow_any_instance_of(ServiceBot::Validators::RaiseIncidentValidation).to receive(:incident_fields).and_return(@account.ticket_fields_from_cache.select { |field| field.name.in?(['agent']) })
      # stub

      expect(raise_incident.validator.sanitize_fields_param[:agent]).to eq(@agent.id)
    end
  end

  it 'creates a ticket with passed params' do
    requester = add_new_user(@account)
    @agent.make_current
    payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id }
    raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)

    # stub
    allow(raise_incident).to receive(:incident_fields).and_return(@account.ticket_fields_from_cache.select { |field| field.name.in?(['agent']) })
    allow_any_instance_of(ServiceBot::Validators::RaiseIncidentValidation).to receive(:incident_fields).and_return(@account.ticket_fields_from_cache.select { |field| field.name.in?(['agent']) })
    # stub

    raise_incident.execute
    expect(raise_incident.incident_ticket).to be_truthy
  end

  context 'when multi modal flag is enabled' do
    it 'creates a ticket with passed params when multi modal flag is enabled' do
      requester = add_new_user(@account)
      @agent.make_current
      attachments = [{ "url" => "https://valid-s3-url.com/file.txt", "file_name" => "sample.txt", "file_size" => 123, "id" => "123" }]
      payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id, attachments: attachments }
      raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
      allow(raise_incident).to receive(:incident_fields).and_return(@account.ticket_fields_from_cache.select { |field| field.name.in?(['agent']) })
      allow_any_instance_of(ServiceBot::Validators::RaiseIncidentValidation).to receive(:incident_fields).and_return(@account.ticket_fields_from_cache.select { |field| field.name.in?(['agent']) })
      allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:attachment_url_expired?).and_return(true)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:sts_token_expired?).and_return(true)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:fresh_attachment_url).and_return("https://valid-s3-url.com/file.txt")
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:base64_encoded_data).and_return(StringIO.new("data:mock"))
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:attachment_object).and_return(instance_double(Helpdesk::Attachment, id: 123, save: true))
      raise_incident.execute
      expect(raise_incident.incident_ticket).to be_truthy
    end

    it 'creates a ticket without attachments when multi modal flag is enabled and there is no attachment' do
      requester = add_new_user(@account)
      @agent.make_current
      attachments = [{ "url" => "https://valid-s3-url.com/file.txt", "file_name" => "sample.txt", "file_size" => 123, "id" => "123" }]
      payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id, attachments: attachments }
      raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
      allow(raise_incident).to receive(:incident_fields).and_return(@account.ticket_fields_from_cache.select { |field| field.name.in?(['agent']) })
      allow_any_instance_of(ServiceBot::Validators::RaiseIncidentValidation).to receive(:incident_fields).and_return(@account.ticket_fields_from_cache.select { |field| field.name.in?(['agent']) })
      allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:attachment_url_expired?).and_return(false)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:sts_token_expired?).and_return(false)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:fresh_attachment_url).and_return("https://valid-s3-url.com/file.txt")
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:base64_encoded_data).and_return(StringIO.new("data:mock"))
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:attachment_object).and_return(nil)
      raise_incident.execute
      expect(raise_incident.incident_ticket).to be_truthy
    end

    it 'creates a ticket without attachments when multi modal flag is enabled and attachment is invalid' do
      requester = add_new_user(@account)
      @agent.make_current
      attachments = [{ "url" => "https://valid-s3-url.com/file.txt", "file_size" => 123, "id" => "123" }]
      payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id, attachments: attachments }
      raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
      allow(raise_incident).to receive(:incident_fields).and_return(@account.ticket_fields_from_cache.select { |field| field.name.in?(['agent']) })
      allow_any_instance_of(ServiceBot::Validators::RaiseIncidentValidation).to receive(:incident_fields).and_return(@account.ticket_fields_from_cache.select { |field| field.name.in?(['agent']) })
      allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:attachment_url_expired?).and_return(false)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:sts_token_expired?).and_return(false)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:fresh_attachment_url).and_return("https://valid-s3-url.com/file.txt")
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:base64_encoded_data).and_return(StringIO.new("data:mock"))
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:attachment_object).and_return(nil)
      raise_incident.execute
      expect(raise_incident.incident_ticket).to be_truthy
    end
  end

  it 'validates the presence of requester - model validation' do
    @agent.make_current
    field = create_custom_field_ticket('custom_text', :text)
    field.required = true
    field.save!
    payload = { requester: @agent.email, subject: 'Test', description: 'printer issues', field.name.to_sym => 'custom_text_1 value' }
    raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
    raise_incident.execute
    expect(raise_incident.incident_ticket).to be_truthy
  end

  context 'when esm enabled' do
    context 'when account has multiple workspaces' do
      it 'validates the presence of workspace_id' do
        begin

          allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
          requester = add_new_user(@account)
          @agent.make_current
          create_workspace.make_current
          payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id, workspace_id: Workspace.current.display_id }
          raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
          expect(raise_incident.validator.sanitize_fields_param[:workspace_id]).to eq(Workspace.current.display_id)
        ensure

        end
      end

      context 'when account has single workspace' do
        it 'workspace_id field should not be available' do
          begin

            allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
            requester = add_new_user(@account)
            @agent.make_current
            create_workspace.make_current
            payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id, workspace_id: Workspace.current.display_id }
            raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
            expect(raise_incident.validator.sanitize_fields_param[:workspace_id]).to be_nil
          ensure

          end
        end
      end

      context 'when custom field is present' do
        it 'returns selected value from the hash' do
          begin

            ticket_field = create_dropdown_field({ field_alias: "custom_dropdown" })
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_field])
            requester = add_new_user(@account)
            @agent.make_current
            payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id, custom_dropdown: "{\"value\":\"First Choice\",\"id\":1}" }
            raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
            expect(raise_incident.validator.sanitize_fields_param[:custom_dropdown]).to eq('First Choice')
          ensure

            ticket_field.destroy
          end
        end
      end

      context 'when date_field is present' do
        it 'returns selected value from the hash' do
          begin

            field = create_custom_field_ticket('date_field', :date, { required: true })
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([field])
            requester = add_new_user(@account)
            @agent.make_current
            payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id, date_field_1_date: '2020/12/12' }
            raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
            expect(raise_incident.validator.sanitize_fields_param[:date_field_1_date]).to eq('2020/12/12')
          ensure

            field.destroy
          end
        end
      end

      context 'when section_fields is present' do
        it 'returns selected value from the hash' do
          begin

            ticket_section_field = create_custom_dropdown_field_and_add_section({ name: 'custom_dropdown_field' })
            number_field = create_custom_field_ticket('number_field', :number, { required: true })
            link_custom_field_to_section_field(ticket_section_field, number_field)
            ticket_section_field.reload
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_section_field])
            requester = add_new_user(@account)
            @agent.make_current
            payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id, custom_dropdown_field_1: 'First Choice', number_field_1: '123' }
            raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
            expect(raise_incident.validator.sanitize_fields_param[:custom_dropdown_field_1]).to eq('First Choice')
            expect(raise_incident.validator.sanitize_fields_param[:number_field_1]).to eq('123')
          ensure

            ticket_section_field.destroy
            number_field.destroy
          end
        end
      end

      context 'when nested_fields are present in section_fields' do
        it 'returns selected value from the hash' do
          begin

            ticket_section_field = create_custom_dropdown_field_and_add_section({ name: 'custom_dropdown_field' })
            number_field = create_custom_field_ticket('number_field', :number, { required: true })
            link_custom_field_to_section_field(ticket_section_field, number_field)
            ticket_section_field.reload
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_section_field])
            requester = add_new_user(@account)
            @agent.make_current
            payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id, custom_dropdown_field_1: 'First Choice', number_field_1: '123' }
            raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
            expect(raise_incident.validator.sanitize_fields_param[:custom_dropdown_field_1]).to eq('First Choice')
            expect(raise_incident.validator.sanitize_fields_param[:number_field_1]).to eq('123')
          ensure

            ticket_section_field.destroy
            number_field.destroy
          end
        end
      end

      context 'when nested_fields are present' do
        it 'returns selected value from the hash' do
          begin

            ticket_field = create_dropdown_field({ field_alias: "custom_dropdown_1" })
            ticket_text_field = create_custom_field_ticket('number_field', :number, { required: true })
            allow_any_instance_of(Helpdesk::TicketField).to receive(:nested_ticket_fields).and_return([ticket_field])
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_text_field])
            requester = add_new_user(@account)
            @agent.make_current
            payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id, custom_dropdown_1: 'First Choice', number_field_1: 'Second Choice' }
            raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
            expect(raise_incident.validator.sanitize_fields_param[:custom_dropdown_1]).to eq('First Choice')
            expect(raise_incident.validator.sanitize_fields_param[:number_field_1]).to eq('Second Choice')
          ensure

            ticket_field.destroy
          end
        end
      end

      context 'when section field is archived' do
        it 'skips validation for archived section field' do
          begin
            ticket_section_field = create_custom_dropdown_field_and_add_section({ name: 'custom_dropdown_field' })
            number_field = create_custom_field_ticket('number_field', :number, { required: true })
            number_field.state = Helpdesk::TicketField::FIELD_STATES[:archived]
            number_field.save!
            number_field.reload
            link_custom_field_to_section_field(ticket_section_field, number_field)
            ticket_section_field.reload
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_section_field])
            requester = add_new_user(@account)
            @agent.make_current
            payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id, custom_dropdown_field_1: 'First Choice' }
            raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
            expect(raise_incident.valid?).to be true
            expect(raise_incident.validator.sanitize_fields_param[:custom_dropdown_field_1]).to eq('First Choice')
            expect(raise_incident.validator.sanitize_fields_param[:number_field_1]).to be_nil
          ensure
            ticket_section_field.destroy
            number_field.destroy
          end
        end
      end

      context 'when dropdown field is present and section is present for the selected choice' do
        it 'validates params and creates ticket with passed params' do
          begin

            ticket_section_field = create_custom_dropdown_field_and_add_section({ name: 'custom_dropdown_field' })
            number_field = create_custom_field_ticket('cf_' + Faker::Lorem.characters(number: 10), :number, { required: true })
            link_custom_field_to_section_field(ticket_section_field, number_field)
            ticket_section_field.reload
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_section_field])
            allow_any_instance_of(ServiceBot::Validators::RaiseIncidentValidation).to receive(:validate_field).and_return(true)
            requester = add_new_user(@account)
            @agent.make_current
            label = "custom_dropdown_field_#{@account.id}"
            payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id, custom_dropdown: "{\"value\":\"First Choice\",\"id\":1}", "#{label}": 'First Choice' }
            raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
            raise_incident.execute
            expect(raise_incident.incident_ticket).to be_truthy
          ensure

            ticket_section_field.destroy
            number_field.destroy
          end
        end
      end

      context 'when dropdown field is present and section is not present for the selected choice' do
        it 'validates params and creates ticket with passed params' do
          begin

            ticket_section_field = create_custom_dropdown_field_and_add_section({ name: 'custom_dropdown_field' })
            number_field = create_custom_field_ticket('cf_' + Faker::Lorem.characters(number: 10), :number, { required: true })
            link_custom_field_to_section_field(ticket_section_field, number_field)
            ticket_section_field.reload
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_section_field])
            requester = add_new_user(@account)
            @agent.make_current
            label = "custom_dropdown_field_#{@account.id}"
            payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id, custom_dropdown: "{\"value\":\"First Choice\",\"id\":1}", "#{label}": 'Second Choice' }
            raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
            raise_incident.execute
            expect(raise_incident.incident_ticket).to be_truthy
          ensure

            ticket_section_field.destroy
            number_field.destroy
          end
        end
      end

      context 'when nested field is present and section is present for the selected choice' do
        it 'validates params and creates ticket with passed params' do
          begin

            ticket_section_field = create_custom_dropdown_field_and_add_section({ name: 'custom_dropdown_field' })
            ticket_text_field_number = create_custom_field_ticket('cf_' + Faker::Lorem.characters(number: 10), :number, { required: true })
            link_custom_field_to_section_field(ticket_section_field, ticket_text_field_number)
            ticket_section_field.reload
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([ticket_section_field])
            allow_any_instance_of(ServiceBot::Validators::RaiseIncidentValidation).to receive(:validate_field).and_return(true)
            allow_any_instance_of(Helpdesk::TicketField).to receive(:field_type).and_return("nested_field")
            allow_any_instance_of(Helpdesk::TicketField).to receive(:has_section?).and_return(true)
            allow_any_instance_of(Helpdesk::TicketField).to receive(:nested_ticket_fields).and_return([ticket_text_field_number])
            requester = add_new_user(@account)
            @agent.make_current
            label = "custom_dropdown_field_#{@account.id}"
            payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id, custom_dropdown: "{\"value\":\"First Choice\",\"id\":1}", "#{label}": 'First Choice' }
            raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
            raise_incident.execute
            expect(raise_incident.incident_ticket).to be_truthy
          ensure

            ticket_section_field.destroy
            ticket_text_field_number.destroy
          end
        end
      end

      context 'when default_department is present' do
        it 'validates params and creates ticket with passed params' do
          begin

            field = @account.ticket_fields.find_by(field_type: :default_department)
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([field])
            allow_any_instance_of(ServiceBot::Validators::RaiseIncidentValidation).to receive(:validate_field).and_return(true)
            requester = add_new_user(@account).make_current
            label = "custom_dropdown_field_#{@account.id}"
            payload = { requester: requester.email, subject: 'Test', description: 'printer issues', agent: @agent.id, custom_dropdown: "{\"value\":\"First Choice\",\"id\":1}", "#{label}": 'First Choice' }
            raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
            raise_incident.execute
            expect(raise_incident.incident_ticket).to be_truthy
          ensure

            field.destroy
          end
        end
      end
    end

    context 'when msteams_esm_workspace_enabled? is true' do

      context 'when account is in multi workspace mode' do
        it 'validates the presence of workspace id' do
          @agent.make_current
          allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
          allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
          workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
          payload = { requester: @agent.email, subject: 'Test', description: 'printer issues', workspace_id: workspace.display_id }
          raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :ms_teams)
          expect(raise_incident.validator.sanitize_fields_param[:workspace_id]).to eq(workspace.display_id)
        end
      end

      context 'when account is in single workspace mode' do
        it 'validates workspace id is set to nil' do
          @agent.make_current
          workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
          allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)

          payload = { requester: @agent.email, subject: 'Test', description: 'printer issues', workspace_id: workspace.display_id }
          raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :ms_teams)
          expect(raise_incident.validator.sanitize_fields_param[:workspace_id]).to be nil
        end
      end
    end
  end

  describe '#limited_attachment_ids' do
    let(:attachment1) { double('Attachment', id: 1, content_file_size: 10.megabytes) }
    let(:attachment2) { double('Attachment', id: 2, content_file_size: 20.megabytes) }
    let(:attachment3) { double('Attachment', id: 3, content_file_size: 15.megabytes) }
    let(:validator_double) do
      instance_double(ServiceBot::Validators::RaiseIncidentValidation, sanitize_fields_param: { attachments: attachments })
    end

    before do
      @agent.make_current
      allow(Account.current).to receive(:mee_multi_modal_support?).and_return(true)
      allow(ServiceBot::Validators::RaiseIncidentValidation).to receive(:new).and_return(validator_double)
    end

    context 'returns only attachments within the max size limit cumulatively' do
      let(:attachments) { [attachment1, attachment2, attachment3] } # total = 45MB

      it 'returns ids within the limit' do
        service = described_class.new(payload: { attachments: [1, 2, 3] })
        service.execute

        expect(service.send(:limited_attachment_ids)).to eq([1, 2]) # 10 + 20 = 30MB, stops before 15MB
      end
    end

    context 'when the first attachment exceeds the limit' do
      let(:attachments) { [double('Attachment', id: 9, content_file_size: 50.megabytes)] }

      it 'returns an empty array' do
        service = described_class.new(payload: { attachments: [9] })
        service.execute

        expect(service.send(:limited_attachment_ids)).to eq([])
      end
    end

    context 'when all attachments are within the size limit' do
      let(:attachments) do
        [
          double('Attachment', id: 4, content_file_size: 5.megabytes),
          double('Attachment', id: 5, content_file_size: 10.megabytes),
          double('Attachment', id: 6, content_file_size: 10.megabytes)
        ]
      end

      it 'returns all attachment ids' do
        service = described_class.new(payload: { attachments: [4, 5, 6] })
        service.execute

        expect(service.send(:limited_attachment_ids)).to eq([4, 5, 6])
      end
    end

    context 'when attachments param is blank' do
      let(:attachments) { [] }

      it 'returns an empty array' do
        service = described_class.new(payload: { attachments: [] })
        service.execute

        expect(service.send(:limited_attachment_ids)).to eq([])
      end
    end
  end

  describe 'MSP mode', account_mode: :msp do
    context 'Client specific requester Validation' do
      let(:client) { create_client(primary: false) }
      let(:requester) { add_new_user(@account) }

      before do
        requester.workspace_users.create(workspace_id: client.display_id)
        @agent.make_current
      end
      def build_payload(requester_email:, workspace_id:, **overrides)
        {
          requester: requester_email,
          subject: 'Test subject',
          description: 'Test description',
          status: ::Ticket::TicketField::TicketStatus::OPEN,
          priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
          workspace_id: workspace_id
        }.merge(overrides)
      end

      it 'checks for requester presence' do
        payload = build_payload(requester_email: requester.email, workspace_id: client.display_id)
        raise_incident = ServiceBot::Services::RaiseIncident.new(payload: payload, channel: :slack)
        expect(raise_incident.validator.valid?).to be true
        expect(raise_incident.validator.errors).to be_empty
      end

      it 'validates requester belongs to workspace' do
        payload = build_payload(requester_email: requester.email, workspace_id: client.display_id)
        validator = ServiceBot::Validators::RaiseIncidentValidation.new(payload)
        expect(validator.valid?).to be true
        expect(validator.errors[:base]).to be_empty
      end

      it 'fails validation when requester tries to create ticket with another workspace_id' do
        requester.make_current
        payload = build_payload(requester_email: requester.email, workspace_id: ::Client::MSP_CLIENT_DISPLAY_ID)
        validator = ServiceBot::Validators::RaiseIncidentValidation.new(payload)
        expect(validator.valid?).to be false
      end

      it 'fails validation when agent tries to create with requestor email and another workspace_id' do
        payload = build_payload(requester_email: requester.email, workspace_id: ::Client::MSP_CLIENT_DISPLAY_ID)
        validator = ServiceBot::Validators::RaiseIncidentValidation.new(payload)
        expect(validator.valid?).to be false
      end

      it 'allows agent to create with agent email and any workspace_id' do
        payload = build_payload(requester_email: @agent.email, workspace_id: ::Client::MSP_CLIENT_DISPLAY_ID)
        validator = ServiceBot::Validators::RaiseIncidentValidation.new(payload)
        expect(validator.valid?).to be true
      end

      it 'fails validation when invalid email is given' do
        payload = build_payload(requester_email: "random", workspace_id: ::Client::MSP_CLIENT_DISPLAY_ID)
        validator = ServiceBot::Validators::RaiseIncidentValidation.new(payload)
        expect(validator.valid?).to be false
      end

      context 'invalid workspace_id' do
        before do
          Workspace.reset_current
        end

        it 'fails validation when invalid workspace_id is given' do
          payload = build_payload(requester_email: "xyz@abcd.com", workspace_id: 9999)
          validator = ServiceBot::Validators::RaiseIncidentValidation.new(payload)
          expect(validator.valid?).to be false
        end

        context 'requester case' do
          before do
            requester.make_current
          end
          it 'fails validation when invalid workspace_id' do
            payload = build_payload(requester_email: requester.email, workspace_id: 9999)
            validator = ServiceBot::Validators::RaiseIncidentValidation.new(payload)
            expect(validator.valid?).to be false
          end
        end
      end

      context 'blocked user' do
        let(:blocked_requester) { add_new_user(@account, { blocked: true }) }
        before do
          blocked_requester.workspace_users.create(workspace_id: client.display_id)
          requester.make_current
        end
        it 'fails validation when user is blocked' do
          payload = build_payload(requester_email: blocked_requester.email, workspace_id: client.display_id)
          validator = ServiceBot::Validators::RaiseIncidentValidation.new(payload)
          expect(validator.valid?).to be false
        end
      end

      context 'client is inactive' do
        let(:inactive_client) { create_client(primary: false, state: Workspace::WORKSPACE_STATE[:inactive]) }
        let(:requester) { add_new_user(@account, { blocked: true }) }
        before do
          requester = add_new_user(@account, { blocked: true })
          requester.workspace_users.create(workspace_id: inactive_client.display_id)
          requester.make_current
        end
        it 'fails validation' do
          payload = build_payload(requester_email: requester.email, workspace_id: inactive_client.display_id)
          validator = ServiceBot::Validators::RaiseIncidentValidation.new(payload)
          expect(validator.valid?).to be false
        end
      end

      context 'new client' do
        let(:different_client) { create_client(primary: false) }
        it 'fails validation when requester does not belong to workspace' do
          payload = build_payload(requester_email: requester.email, workspace_id: different_client.display_id)
          validator = ServiceBot::Validators::RaiseIncidentValidation.new(payload)
          expect(validator.valid?).to be false
        end
      end

      context 'validate email_domains' do

        context 'workspace with custom domain' do
          let(:client_with_domain) { create_client(primary: false, email_domains: "abc.com") }
          before do
            client_with_domain.make_current
            @agent.make_current
          end
          it 'when new requester tries to create ticket with same email_domain' do
            payload = build_payload(requester_email: "xyz@abc.com", workspace_id: client_with_domain.display_id)
            validator = ServiceBot::Validators::RaiseIncidentValidation.new(payload)
            expect(validator.valid?).to be true
          end

          it 'fails validation when requester email domain belongs to some other client' do
            payload = build_payload(requester_email: "xyz@abc.com", workspace_id: client.display_id)
            validator = ServiceBot::Validators::RaiseIncidentValidation.new(payload)
            expect(validator.valid?).to be false
          end
        end

        it 'should not fail when No email domain belongs mapped to workspace' do
          payload = build_payload(requester_email: "xyz@abc.com", workspace_id: client.display_id)
          validator = ServiceBot::Validators::RaiseIncidentValidation.new(payload)
          expect(validator.valid?).to be true
        end
      end
    end
  end
end
