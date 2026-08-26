# frozen_string_literal: true

require_relative '../../spec_helper'

describe ::Ticket::TicketBlueprint, 'journey_data', type: :blueprint do
  include TicketHelper

  describe 'get_journey_requests' do
    include Ticket::BlueprintHelpers::Ticket

    let(:test_ticket) { create_ticket }

    context 'when ESM journeys association is enabled' do
      before do
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
      end

      it 'logs the request and calls journey request methods' do
        allow(self).to receive(:get_journey_request_data).with(test_ticket).and_return([])
        allow(self).to receive(:render_journey_request_blueprint).with([]).and_return({})
        result = get_journey_requests(test_ticket)
        expect(self).to have_received(:get_journey_request_data).with(test_ticket)
        expect(self).to have_received(:render_journey_request_blueprint).with([])
        expect(result).to eq({})
      end

      it 'processes journey data when available' do
        mock_journey_data = [
          { id: 123, name: 'Test Journey 1' },
          { id: 456, name: 'Test Journey 2' }
        ]
        mock_rendered_data = { journey_requests: mock_journey_data }

        expect(Rails.logger).to receive(:info).with("Fetching journey requests for ticket #{test_ticket.id}")
        allow(self).to receive(:get_journey_request_data).with(test_ticket).and_return(mock_journey_data)
        allow(self).to receive(:render_journey_request_blueprint).with(mock_journey_data).and_return(mock_rendered_data)

        result = get_journey_requests(test_ticket)
        expect(result).to eq(mock_rendered_data)
      end
    end

    context 'when ESM journeys association is disabled' do
      before do
        allow(Account.current).to receive(:journeys_enabled?).and_return(false)
      end

      it 'returns nil without processing journey requests' do
        allow(self).to receive(:get_journey_request_data)
        allow(self).to receive(:render_journey_request_blueprint)

        result = get_journey_requests(test_ticket)

        expect(self).not_to have_received(:get_journey_request_data)
        expect(self).not_to have_received(:render_journey_request_blueprint)
        expect(result).to be_nil
      end
    end
  end

  describe 'get_journey_data helper method' do
    include Ticket::BlueprintHelpers::Ticket

    let(:test_ticket) { create_ticket }
    let(:mock_journey_service) { double('Journeys::JourneyService') }
    let(:attachment_field_type) { ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment] }

    context 'when journeys is enabled' do
      before do
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
        allow(Journeys::JourneyService).to receive(:new).and_return(mock_journey_service)
      end

      it 'executes all code paths for simple fields and groups by form_name' do
        journey_fields = [
          { 'field_label' => 'Name', 'field_value' => 'John', 'field_type' => 1001, 'form_name' => 'Employee Onboarding' },
          { 'field_label' => 'Email', 'field_value' => 'john@test.com', 'field_type' => 1012, 'form_name' => 'Employee Onboarding' }
        ]
        expect(Rails.logger).to receive(:info).with("Fetching journey data for ticket #{test_ticket.display_id}")
        expect(mock_journey_service).to receive(:get_journey_data_response).with(test_ticket.display_id).and_return(journey_fields)

        result = get_journey_data(test_ticket)

        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(result.first[:form_name]).to eq('Employee Onboarding')
        expect(result.first[:fields]).to eq({ 'Name' => 'John', 'Email' => 'john@test.com' })
      end

      it 'handles attachment fields with full field_value TC-61799987' do
        journey_fields = [
          { 'field_label' => 'Files', 'field_value' => [
            { 'id' => 1, 'name' => 'test.pdf', 'content_type' => 'application/pdf', 'attachment_url' => 'url', 'size' => 100 }
          ], 'field_type' => attachment_field_type, 'form_name' => 'Document Upload' }
        ]
        allow(Rails.logger).to receive(:info)
        expect(mock_journey_service).to receive(:get_journey_data_response).with(test_ticket.display_id).and_return(journey_fields)

        result = get_journey_data(test_ticket)

        expect(result).to be_an(Array)
        expect(result.first[:form_name]).to eq('Document Upload')
        expect(result.first[:fields]['Files']).to be_an(Array)
        expect(result.first[:fields]['Files'].first['id']).to eq(1)
        expect(result.first[:fields]['Files'].first['name']).to eq('test.pdf')
        expect(result.first[:fields]['Files'].first['size']).to eq(100)
      end

      it 'returns nil for blank journey fields' do
        allow(Rails.logger).to receive(:info)
        expect(mock_journey_service).to receive(:get_journey_data_response).with(test_ticket.display_id).and_return([])

        result = get_journey_data(test_ticket)

        expect(result).to be_nil
      end

      it 'returns nil for nil journey fields TC-61799971' do
        allow(Rails.logger).to receive(:info)
        expect(mock_journey_service).to receive(:get_journey_data_response).with(test_ticket.display_id).and_return(nil)

        result = get_journey_data(test_ticket)

        expect(result).to be_nil
      end

      it 'skips fields without field_label or form_name' do
        journey_fields = [
          { 'field_label' => 'Valid', 'field_value' => 'Value1', 'field_type' => 1001, 'form_name' => 'Test Form' },
          { 'field_label' => nil, 'field_value' => 'Value2', 'field_type' => 1001, 'form_name' => 'Test Form' },
          { 'field_value' => 'Value3', 'field_type' => 1001, 'form_name' => 'Test Form' },
          { 'field_label' => 'No Form', 'field_value' => 'Value4', 'field_type' => 1001 }
        ]
        allow(Rails.logger).to receive(:info)
        expect(mock_journey_service).to receive(:get_journey_data_response).with(test_ticket.display_id).and_return(journey_fields)

        result = get_journey_data(test_ticket)

        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(result.first[:form_name]).to eq('Test Form')
        expect(result.first[:fields]).to eq({ 'Valid' => 'Value1' })
      end

      it 'handles non-array attachment field values' do
        journey_fields = [
          { 'field_label' => 'Attachment', 'field_value' => 'not_an_array', 'field_type' => attachment_field_type, 'form_name' => 'Docs Form' }
        ]
        allow(Rails.logger).to receive(:info)
        expect(mock_journey_service).to receive(:get_journey_data_response).with(test_ticket.display_id).and_return(journey_fields)

        result = get_journey_data(test_ticket)

        expect(result).to be_an(Array)
        expect(result.first[:fields]['Attachment']).to eq('not_an_array')
      end

      it 'processes multiple attachments with full data' do
        journey_fields = [
          { 'field_label' => 'Docs', 'field_value' => [
            { 'id' => 1, 'name' => 'file1.pdf', 'content_type' => 'pdf', 'attachment_url' => 'url1' },
            { 'id' => 2, 'name' => 'file2.pdf', 'content_type' => 'pdf', 'attachment_url' => 'url2' }
          ], 'field_type' => attachment_field_type, 'form_name' => 'Upload Form' }
        ]
        allow(Rails.logger).to receive(:info)
        expect(mock_journey_service).to receive(:get_journey_data_response).with(test_ticket.display_id).and_return(journey_fields)

        result = get_journey_data(test_ticket)

        expect(result).to be_an(Array)
        expect(result.first[:fields]['Docs'].length).to eq(2)
        expect(result.first[:fields]['Docs'][0]['name']).to eq('file1.pdf')
        expect(result.first[:fields]['Docs'][1]['name']).to eq('file2.pdf')
      end

      it 'groups fields by form_name to avoid duplicate field_label conflicts TC-61806951' do
        journey_fields = [
          { 'field_label' => 'Email', 'field_value' => 'onboarding@test.com', 'field_type' => 1012, 'form_name' => 'Employee Onboarding' },
          { 'field_label' => 'Name', 'field_value' => 'John', 'field_type' => 1001, 'form_name' => 'Employee Onboarding' },
          { 'field_label' => 'Email', 'field_value' => 'documents@test.com', 'field_type' => 1012, 'form_name' => 'Document Collection' },
          { 'field_label' => 'Name', 'field_value' => 'Jane', 'field_type' => 1001, 'form_name' => 'Document Collection' }
        ]
        allow(Rails.logger).to receive(:info)
        expect(mock_journey_service).to receive(:get_journey_data_response).with(test_ticket.display_id).and_return(journey_fields)

        result = get_journey_data(test_ticket)

        expect(result).to be_an(Array)
        expect(result.length).to eq(2)

        onboarding_form = result.find { |f| f[:form_name] == 'Employee Onboarding' }
        documents_form = result.find { |f| f[:form_name] == 'Document Collection' }

        expect(onboarding_form[:fields]['Email']).to eq('onboarding@test.com')
        expect(onboarding_form[:fields]['Name']).to eq('John')
        expect(documents_form[:fields]['Email']).to eq('documents@test.com')
        expect(documents_form[:fields]['Name']).to eq('Jane')
      end
    end

    context 'when journeys is disabled' do
      before do
        allow(Account.current).to receive(:journeys_enabled?).and_return(false)
      end

      it 'returns nil without calling service' do
        expect(Journeys::JourneyService).not_to receive(:new)

        result = get_journey_data(test_ticket)

        expect(result).to be_nil
      end
    end
  end

  describe 'journey_data through blueprint rendering' do
    let(:test_ticket) { create_ticket }

    context 'when journeys is enabled' do
      before do
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
      end

      it 'renders journey_data with simple fields grouped by form_name through blueprint' do
        expected_data = [
          { form_name: 'Employee Onboarding', fields: { 'Name' => 'Test User', 'Email' => 'test@example.com' } }
        ]
        allow(Ticket::TicketBlueprint).to receive(:get_journey_data).and_return(expected_data)

        result = ::Ticket::TicketBlueprint.render_as_hash(test_ticket, view: :public_show, sideload_options: ['journey_data'])

        expect(result[:journey_data]).to be_present
        expect(result[:journey_data]).to be_an(Array)
        expect(result[:journey_data].first[:form_name]).to eq('Employee Onboarding')
        expect(result[:journey_data].first[:fields]).to eq({ 'Name' => 'Test User', 'Email' => 'test@example.com' })
      end

      it 'renders journey_data with file attachments through blueprint' do
        expected_data = [
          {
            form_name: 'Document Upload',
            fields: {
              'Document' => [
                { 'id' => 456, 'name' => 'report.pdf', 'content_type' => 'application/pdf', 'attachment_url' => '/attachments/file' }
              ]
            }
          }
        ]
        allow(Ticket::TicketBlueprint).to receive(:get_journey_data).and_return(expected_data)

        result = ::Ticket::TicketBlueprint.render_as_hash(test_ticket, view: :public_show, sideload_options: ['journey_data'])

        expect(result[:journey_data]).to be_present
        expect(result[:journey_data].first[:fields]['Document']).to be_an(Array)
        expect(result[:journey_data].first[:fields]['Document'].first['id']).to eq(456)
      end

      it 'renders nil journey_data when service returns blank through blueprint' do
        allow(Ticket::TicketBlueprint).to receive(:get_journey_data).and_return(nil)

        result = ::Ticket::TicketBlueprint.render_as_hash(test_ticket, view: :public_show, sideload_options: ['journey_data'])

        expect(result[:journey_data]).to be_nil
      end

      it 'does not include journey_data when not in sideload_options' do
        result = ::Ticket::TicketBlueprint.render_as_hash(test_ticket, view: :public_show, sideload_options: [])

        expect(result).not_to have_key(:journey_data)
      end

      it 'handles multiple forms with fields through blueprint' do
        expected_data = [
          { form_name: 'Form A', fields: { 'Valid Field' => 'Valid Value' } },
          { form_name: 'Form B', fields: { 'Another Valid' => 'Another Value' } }
        ]
        allow(Ticket::TicketBlueprint).to receive(:get_journey_data).and_return(expected_data)

        result = ::Ticket::TicketBlueprint.render_as_hash(test_ticket, view: :public_show, sideload_options: ['journey_data'])

        expect(result[:journey_data]).to be_present
        expect(result[:journey_data].length).to eq(2)
        expect(result[:journey_data].map { |f| f[:form_name] }).to contain_exactly('Form A', 'Form B')
      end

      it 'processes attachment field type correctly through blueprint' do
        expected_data = [
          {
            form_name: 'Mixed Form',
            fields: {
              'Files' => [
                { 'id' => 1, 'name' => 'doc1.pdf', 'content_type' => 'application/pdf', 'attachment_url' => 'url1' },
                { 'id' => 2, 'name' => 'doc2.pdf', 'content_type' => 'application/pdf', 'attachment_url' => 'url2' }
              ],
              'Not Files' => 'string value'
            }
          }
        ]
        allow(Ticket::TicketBlueprint).to receive(:get_journey_data).and_return(expected_data)

        result = ::Ticket::TicketBlueprint.render_as_hash(test_ticket, view: :public_show, sideload_options: ['journey_data'])

        expect(result[:journey_data]).to be_present
        expect(result[:journey_data].first[:fields]['Files']).to be_an(Array)
        expect(result[:journey_data].first[:fields]['Files'].length).to eq(2)
        expect(result[:journey_data].first[:fields]['Not Files']).to eq('string value')
      end
    end

    context 'when journeys is disabled' do
      before do
        allow(Account.current).to receive(:journeys_enabled?).and_return(false)
      end

      it 'does not render journey_data through blueprint' do
        allow(Ticket::TicketBlueprint).to receive(:get_journey_data).and_return(nil)

        result = ::Ticket::TicketBlueprint.render_as_hash(test_ticket, view: :public_show, sideload_options: ['journey_data'])

        expect(result[:journey_data]).to be_nil
      end
    end
  end

  describe 'journey_data integration tests with complex scenarios' do
    include Ticket::BlueprintHelpers::Ticket

    let(:sr_ticket) { create_ticket }
    let(:mock_journey_service) { double('Journeys::JourneyService') }
    let(:attachment_field_type) { ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment] }

    before do
      allow(Account.current).to receive(:journeys_enabled?).and_return(true)
      allow(Journeys::JourneyService).to receive(:new).and_return(mock_journey_service)
    end

    context 'SR ticket created with Journey Request and SR Task' do
      it 'includes journey data from both initiator form and SR task form grouped by form_name' do
        journey_fields = [
          { 'field_label' => 'Employee Name', 'field_value' => 'John Doe', 'field_type' => 1001, 'form_name' => 'Employee Onboarding Form' },
          { 'field_label' => 'Employee Email', 'field_value' => 'john.doe@company.com', 'field_type' => 1012, 'form_name' => 'Employee Onboarding Form' },
          { 'field_label' => 'Department', 'field_value' => 'IT Department', 'field_type' => 1001, 'form_name' => 'Employee Onboarding Form' },
          { 'field_label' => 'Asset Type', 'field_value' => 'Laptop', 'field_type' => 1002, 'form_name' => 'Asset Request Form' },
          { 'field_label' => 'Asset Model', 'field_value' => 'MacBook Pro', 'field_type' => 1001, 'form_name' => 'Asset Request Form' },
          { 'field_label' => 'Quantity', 'field_value' => '1', 'field_type' => 1003, 'form_name' => 'Asset Request Form' }
        ]

        allow(Rails.logger).to receive(:info)
        expect(mock_journey_service).to receive(:get_journey_data_response).with(sr_ticket.display_id).and_return(journey_fields)

        result = get_journey_data(sr_ticket)

        expect(result).to be_an(Array)
        expect(result.length).to eq(2)

        onboarding_form = result.find { |f| f[:form_name] == 'Employee Onboarding Form' }
        expect(onboarding_form[:fields]['Employee Name']).to eq('John Doe')
        expect(onboarding_form[:fields]['Employee Email']).to eq('john.doe@company.com')
        expect(onboarding_form[:fields]['Department']).to eq('IT Department')

        asset_form = result.find { |f| f[:form_name] == 'Asset Request Form' }
        expect(asset_form[:fields]['Asset Type']).to eq('Laptop')
        expect(asset_form[:fields]['Asset Model']).to eq('MacBook Pro')
        expect(asset_form[:fields]['Quantity']).to eq('1')
      end

      it 'renders combined journey data through blueprint API' do
        combined_data = [
          { form_name: 'Employee Onboarding Form', fields: { 'Employee Name' => 'Jane Smith', 'Employee Email' => 'jane.smith@company.com' } },
          { form_name: 'Asset Request Form', fields: { 'Asset Type' => 'Desktop', 'Asset Model' => 'iMac', 'Start Date' => '2024-01-15' } }
        ]

        allow(Ticket::TicketBlueprint).to receive(:get_journey_data).and_return(combined_data)

        result = ::Ticket::TicketBlueprint.render_as_hash(sr_ticket, view: :public_show, sideload_options: ['journey_data'])

        expect(result[:journey_data]).to be_present
        expect(result[:journey_data]).to be_an(Array)
        expect(result[:journey_data].length).to eq(2)
        expect(result[:journey_data].map { |f| f[:form_name] }).to contain_exactly('Employee Onboarding Form', 'Asset Request Form')
      end
    end

    context 'journey data with Section fields TC-61799986' do
      it 'handles fields organized in sections grouped by form_name' do
        journey_fields = [
          { 'field_label' => 'Full Name', 'field_value' => 'Alice Johnson', 'field_type' => 1001, 'form_name' => 'Employee Onboarding Form' },
          { 'field_label' => 'Employee ID', 'field_value' => 'EMP12345', 'field_type' => 1001, 'form_name' => 'Employee Onboarding Form' },
          { 'field_label' => 'Position', 'field_value' => 'Senior Developer', 'field_type' => 1001, 'form_name' => 'Employee Onboarding Form' },
          { 'field_label' => 'Device Type', 'field_value' => 'Laptop', 'field_type' => 1002, 'form_name' => 'Employee Onboarding Form' },
          { 'field_label' => 'Operating System', 'field_value' => 'macOS', 'field_type' => 1002, 'form_name' => 'Employee Onboarding Form' },
          { 'field_label' => 'VPN Access', 'field_value' => 'Yes', 'field_type' => 1005, 'form_name' => 'Employee Onboarding Form' },
          { 'field_label' => 'Admin Rights', 'field_value' => 'No', 'field_type' => 1005, 'form_name' => 'Employee Onboarding Form' }
        ]

        allow(Rails.logger).to receive(:info)
        expect(mock_journey_service).to receive(:get_journey_data_response).with(sr_ticket.display_id).and_return(journey_fields)

        result = get_journey_data(sr_ticket)

        expect(result).to be_an(Array)
        expect(result.length).to eq(1)

        form = result.first
        expect(form[:form_name]).to eq('Employee Onboarding Form')
        expect(form[:fields].keys.length).to eq(7)
        expect(form[:fields]['Full Name']).to eq('Alice Johnson')
        expect(form[:fields]['VPN Access']).to eq('Yes')
      end

      it 'renders section fields through blueprint' do
        section_data = [
          { form_name: 'Employee Form', fields: { 'Employee Name' => 'Bob Wilson', 'Department' => 'Engineering', 'Manager' => 'Sarah Davis', 'Laptop Model' => 'ThinkPad X1', 'Monitor Count' => '2' } }
        ]

        allow(Ticket::TicketBlueprint).to receive(:get_journey_data).and_return(section_data)

        result = ::Ticket::TicketBlueprint.render_as_hash(sr_ticket, view: :public_show, sideload_options: ['journey_data'])

        expect(result[:journey_data]).to be_present
        expect(result[:journey_data]).to be_an(Array)
        expect(result[:journey_data].first[:form_name]).to eq('Employee Form')
        expect(result[:journey_data].first[:fields].keys.length).to eq(5)
      end

      it 'handles section fields with attachments grouped by form_name' do
        journey_fields = [
          { 'field_label' => 'Employee Name', 'field_value' => 'Carol White', 'field_type' => 1001, 'form_name' => 'Personal Info Form' },
          { 'field_label' => 'ID Proof', 'field_value' => [{ 'id' => 101, 'name' => 'id_card.pdf', 'content_type' => 'application/pdf', 'attachment_url' => '/attachments/id_card.pdf' }], 'field_type' => attachment_field_type, 'form_name' => 'Personal Info Form' },
          { 'field_label' => 'Background Check', 'field_value' => [{ 'id' => 102, 'name' => 'background.pdf', 'content_type' => 'application/pdf', 'attachment_url' => '/attachments/background.pdf' }], 'field_type' => attachment_field_type, 'form_name' => 'Documents Form' }
        ]

        allow(Rails.logger).to receive(:info)
        expect(mock_journey_service).to receive(:get_journey_data_response).with(sr_ticket.display_id).and_return(journey_fields)

        result = get_journey_data(sr_ticket)

        expect(result).to be_an(Array)
        expect(result.length).to eq(2)

        personal_form = result.find { |f| f[:form_name] == 'Personal Info Form' }
        docs_form = result.find { |f| f[:form_name] == 'Documents Form' }

        expect(personal_form[:fields]['Employee Name']).to eq('Carol White')
        expect(personal_form[:fields]['ID Proof']).to be_an(Array)
        expect(docs_form[:fields]['Background Check']).to be_an(Array)
      end
    end

    context 'journey data with Dynamic Section fields' do
      it 'handles dynamic/repeating section fields grouped by form_name' do
        journey_fields = [
          { 'field_label' => 'Primary Contact Name', 'field_value' => 'David Brown', 'field_type' => 1001, 'form_name' => 'Contact Form' },
          { 'field_label' => 'Dependent Name [1]', 'field_value' => 'Emma Brown', 'field_type' => 1001, 'form_name' => 'Contact Form' },
          { 'field_label' => 'Dependent Age [1]', 'field_value' => '12', 'field_type' => 1003, 'form_name' => 'Contact Form' },
          { 'field_label' => 'Relationship [1]', 'field_value' => 'Daughter', 'field_type' => 1001, 'form_name' => 'Contact Form' },
          { 'field_label' => 'Dependent Name [2]', 'field_value' => 'Oliver Brown', 'field_type' => 1001, 'form_name' => 'Contact Form' },
          { 'field_label' => 'Dependent Age [2]', 'field_value' => '8', 'field_type' => 1003, 'form_name' => 'Contact Form' },
          { 'field_label' => 'Relationship [2]', 'field_value' => 'Son', 'field_type' => 1001, 'form_name' => 'Contact Form' },
          { 'field_label' => 'Contact Name [1]', 'field_value' => 'Sarah Brown', 'field_type' => 1001, 'form_name' => 'Emergency Form' },
          { 'field_label' => 'Contact Phone [1]', 'field_value' => '555-0101', 'field_type' => 1004, 'form_name' => 'Emergency Form' }
        ]

        allow(Rails.logger).to receive(:info)
        expect(mock_journey_service).to receive(:get_journey_data_response).with(sr_ticket.display_id).and_return(journey_fields)

        result = get_journey_data(sr_ticket)

        expect(result).to be_an(Array)
        expect(result.length).to eq(2)

        contact_form = result.find { |f| f[:form_name] == 'Contact Form' }
        emergency_form = result.find { |f| f[:form_name] == 'Emergency Form' }

        expect(contact_form[:fields]['Primary Contact Name']).to eq('David Brown')
        expect(contact_form[:fields]['Dependent Name [1]']).to eq('Emma Brown')
        expect(contact_form[:fields]['Dependent Name [2]']).to eq('Oliver Brown')
        expect(emergency_form[:fields]['Contact Name [1]']).to eq('Sarah Brown')
      end

      it 'renders dynamic section fields through blueprint' do
        dynamic_section_data = [
          { form_name: 'Team Form', fields: { 'Manager Name' => 'Michael Scott', 'Team Member [1]' => 'Jim Halpert', 'Team Member [2]' => 'Pam Beesly', 'Team Member [3]' => 'Dwight Schrute', 'Project [1]' => 'Website Redesign', 'Project [2]' => 'Mobile App Launch' } }
        ]

        allow(Ticket::TicketBlueprint).to receive(:get_journey_data).and_return(dynamic_section_data)

        result = ::Ticket::TicketBlueprint.render_as_hash(sr_ticket, view: :public_show, sideload_options: ['journey_data'])

        expect(result[:journey_data]).to be_present
        expect(result[:journey_data]).to be_an(Array)
        expect(result[:journey_data].first[:fields].keys).to include('Team Member [1]', 'Team Member [2]', 'Team Member [3]')
      end

      it 'handles dynamic sections with attachment fields grouped by form_name' do
        journey_fields = [
          { 'field_label' => 'Applicant Name', 'field_value' => 'Eva Martinez', 'field_type' => 1001, 'form_name' => 'Certification Form' },
          { 'field_label' => 'Certificate Name [1]', 'field_value' => 'AWS Certification', 'field_type' => 1001, 'form_name' => 'Certification Form' },
          { 'field_label' => 'Certificate File [1]', 'field_value' => [{ 'id' => 201, 'name' => 'aws_cert.pdf', 'content_type' => 'application/pdf', 'attachment_url' => '/attachments/aws_cert.pdf' }], 'field_type' => attachment_field_type, 'form_name' => 'Certification Form' },
          { 'field_label' => 'Certificate Name [2]', 'field_value' => 'CISSP', 'field_type' => 1001, 'form_name' => 'Certification Form' },
          { 'field_label' => 'Certificate File [2]', 'field_value' => [{ 'id' => 202, 'name' => 'cissp_cert.pdf', 'content_type' => 'application/pdf', 'attachment_url' => '/attachments/cissp_cert.pdf' }], 'field_type' => attachment_field_type, 'form_name' => 'Certification Form' }
        ]

        allow(Rails.logger).to receive(:info)
        expect(mock_journey_service).to receive(:get_journey_data_response).with(sr_ticket.display_id).and_return(journey_fields)

        result = get_journey_data(sr_ticket)

        expect(result).to be_an(Array)
        cert_form = result.find { |f| f[:form_name] == 'Certification Form' }

        expect(cert_form[:fields]['Applicant Name']).to eq('Eva Martinez')
        expect(cert_form[:fields]['Certificate Name [1]']).to eq('AWS Certification')
        expect(cert_form[:fields]['Certificate File [1]']).to be_an(Array)
        expect(cert_form[:fields]['Certificate Name [2]']).to eq('CISSP')
        expect(cert_form[:fields]['Certificate File [2]']).to be_an(Array)
      end
    end

    context 'comprehensive journey data with all scenarios combined' do
      it 'handles initiator form + SR task + sections + dynamic sections + attachments grouped by form_name' do
        journey_fields = [
          { 'field_label' => 'Requester Name', 'field_value' => 'Frank Anderson', 'field_type' => 1001, 'form_name' => 'Employee Onboarding Form' },
          { 'field_label' => 'Requester Email', 'field_value' => 'frank@company.com', 'field_type' => 1012, 'form_name' => 'Employee Onboarding Form' },
          { 'field_label' => 'Employee Full Name', 'field_value' => 'Grace Taylor', 'field_type' => 1001, 'form_name' => 'Employee Onboarding Form' },
          { 'field_label' => 'Employee ID', 'field_value' => 'EMP98765', 'field_type' => 1001, 'form_name' => 'Employee Onboarding Form' },
          { 'field_label' => 'Resume', 'field_value' => [{ 'id' => 301, 'name' => 'resume.pdf', 'content_type' => 'application/pdf', 'attachment_url' => '/attachments/resume.pdf' }], 'field_type' => attachment_field_type, 'form_name' => 'Employee Onboarding Form' },
          { 'field_label' => 'Device Type', 'field_value' => 'Laptop', 'field_type' => 1002, 'form_name' => 'collect_employee_documents' },
          { 'field_label' => 'Accessories', 'field_value' => 'Mouse, Keyboard, Headset', 'field_type' => 1013, 'form_name' => 'collect_employee_documents' },
          { 'field_label' => 'Company Name [1]', 'field_value' => 'Tech Corp', 'field_type' => 1001, 'form_name' => 'collect_employee_documents' },
          { 'field_label' => 'Years [1]', 'field_value' => '3', 'field_type' => 1003, 'form_name' => 'collect_employee_documents' },
          { 'field_label' => 'Company Name [2]', 'field_value' => 'Startup Inc', 'field_type' => 1001, 'form_name' => 'collect_employee_documents' },
          { 'field_label' => 'Years [2]', 'field_value' => '2', 'field_type' => 1003, 'form_name' => 'collect_employee_documents' },
          { 'field_label' => 'Reference Name [1]', 'field_value' => 'Helen Clark', 'field_type' => 1001, 'form_name' => 'collect_employee_documents' },
          { 'field_label' => 'Reference Letter [1]', 'field_value' => [{ 'id' => 401, 'name' => 'ref_letter_1.pdf', 'content_type' => 'application/pdf', 'attachment_url' => '/attachments/ref1.pdf' }], 'field_type' => attachment_field_type, 'form_name' => 'collect_employee_documents' }
        ]

        allow(Rails.logger).to receive(:info)
        expect(mock_journey_service).to receive(:get_journey_data_response).with(sr_ticket.display_id).and_return(journey_fields)

        result = get_journey_data(sr_ticket)

        expect(result).to be_an(Array)
        expect(result.length).to eq(2)

        onboarding_form = result.find { |f| f[:form_name] == 'Employee Onboarding Form' }
        docs_form = result.find { |f| f[:form_name] == 'collect_employee_documents' }

        expect(onboarding_form[:fields]['Requester Name']).to eq('Frank Anderson')
        expect(onboarding_form[:fields]['Resume']).to be_an(Array)
        expect(docs_form[:fields]['Device Type']).to eq('Laptop')
        expect(docs_form[:fields]['Company Name [1]']).to eq('Tech Corp')
        expect(docs_form[:fields]['Reference Letter [1]']).to be_an(Array)
      end

      it 'renders comprehensive journey data through blueprint API' do
        comprehensive_data = [
          { form_name: 'Employee Onboarding Form', fields: { 'Requester Name' => 'Ian Wilson', 'Requester Department' => 'HR', 'New Hire Name' => 'Julia Roberts', 'Position' => 'Software Engineer', 'Start Date' => '2024-02-01' } },
          { form_name: 'Equipment Form', fields: { 'Laptop Model' => 'MacBook Pro M3', 'Phone Model' => 'iPhone 15', 'Software License [1]' => 'Microsoft Office', 'Software License [2]' => 'Adobe Creative Suite', 'Training Module [1]' => 'Company Orientation', 'Training Module [2]' => 'Security Awareness', 'Training Module [3]' => 'Product Knowledge' } }
        ]

        allow(Ticket::TicketBlueprint).to receive(:get_journey_data).and_return(comprehensive_data)

        result = ::Ticket::TicketBlueprint.render_as_hash(sr_ticket, view: :public_show, sideload_options: ['journey_data'])

        expect(result[:journey_data]).to be_present
        expect(result[:journey_data]).to be_an(Array)
        expect(result[:journey_data].length).to eq(2)

        form_names = result[:journey_data].map { |f| f[:form_name] }
        expect(form_names).to contain_exactly('Employee Onboarding Form', 'Equipment Form')

        onboarding_form = result[:journey_data].find { |f| f[:form_name] == 'Employee Onboarding Form' }
        equipment_form = result[:journey_data].find { |f| f[:form_name] == 'Equipment Form' }

        expect(onboarding_form[:fields]).to include('Requester Name', 'New Hire Name')
        expect(equipment_form[:fields]).to include('Software License [1]', 'Training Module [1]')
      end
    end
  end
end
