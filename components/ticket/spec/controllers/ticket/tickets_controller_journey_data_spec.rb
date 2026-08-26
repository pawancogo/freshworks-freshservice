# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::TicketsController, 'journey_data', type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include JsonPattern
  include TicketHelper
  include TestCaseMethods
  include ControllerTestHelper
  include GroupHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include UsersHelper
  include RolesHelper
  include AccountHelper

  before { setup }

  let(:mock_journey_service) { double('Journeys::JourneyService') }

  # Standard journey fields for basic tests
  let(:basic_journey_fields) do
    [
      { 'field_label' => 'New hire name', 'field_value' => 'John Doe', 'field_type' => 1001, 'form_name' => 'Employee Onboarding Form' },
      { 'field_label' => 'Email', 'field_value' => 'john@example.com', 'field_type' => 1012, 'form_name' => 'Employee Onboarding Form' },
      { 'field_label' => 'Start date', 'field_value' => 'Thu, 08 Jan, 2026', 'field_type' => 1001, 'form_name' => 'Employee Onboarding Form' },
      { 'field_label' => 'Department', 'field_value' => 'Engineering', 'field_type' => 1001, 'form_name' => 'Employee Onboarding Form' }
    ]
  end

  context 'with journey_data include parameter' do
    let(:test_ticket) { create_ticket }

    before do
      allow(Account.current).to receive(:journeys_enabled?).and_return(true)
      allow(Journeys::JourneyService).to receive(:new).and_return(mock_journey_service)
      allow(mock_journey_service).to receive(:get_journey_data_response).and_return(nil)
    end

    it 'includes journey_data when requested TC-61799976' do
      allow(mock_journey_service).to receive(:get_journey_data_response).and_return(basic_journey_fields)

      get :show, controller_params(id: test_ticket.display_id, include: 'journey_data')
      assert_response 200

      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_present
      expect(result['ticket']['journey_data']).to be_an(Array)
      expect(result['ticket']['journey_data'].first['form_name']).to eq('Employee Onboarding Form')
      expect(result['ticket']['journey_data'].first['fields']['New hire name']).to eq('John Doe')
    end

    it 'does not include journey_data when not requested' do
      get :show, controller_params(id: test_ticket.display_id)
      assert_response 200

      result = parse_response(@response.body)
      expect(result['ticket']).not_to have_key('journey_data')
    end

    it 'returns nil journey_data when feature is disabled' do
      allow(Account.current).to receive(:journeys_enabled?).and_return(false)

      get :show, controller_params(id: test_ticket.display_id, include: 'journey_data')
      assert_response 200

      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_nil
    end

    it 'includes journey_data with file attachments TC-61799969' do
      attachment_field_type = ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
      journey_fields_with_files = [
        { 'field_label' => 'New hire name', 'field_value' => 'John Doe', 'field_type' => 1001, 'form_name' => 'Employee Onboarding Form' },
        { 'field_label' => 'File upload', 'field_value' => [
          { 'id' => 123, 'name' => 'test.pdf', 'content_type' => 'application/pdf', 'attachment_url' => '/attachments/test.pdf' }
        ], 'field_type' => attachment_field_type, 'form_name' => 'Employee Onboarding Form' }
      ]
      allow(mock_journey_service).to receive(:get_journey_data_response).and_return(journey_fields_with_files)

      get :show, controller_params(id: test_ticket.display_id, include: 'journey_data')
      assert_response 200

      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_an(Array)
      form_fields = result['ticket']['journey_data'].first['fields']
      expect(form_fields['File upload']).to be_an(Array)
      expect(form_fields['File upload'].first).to include('id', 'name', 'content_type', 'attachment_url')
    end

    it 'handles empty journey_data gracefully' do
      allow(mock_journey_service).to receive(:get_journey_data_response).and_return([])

      get :show, controller_params(id: test_ticket.display_id, include: 'journey_data')
      assert_response 200

      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_nil
    end

    it 'handles nil journey_data gracefully' do
      allow(mock_journey_service).to receive(:get_journey_data_response).and_return(nil)

      get :show, controller_params(id: test_ticket.display_id, include: 'journey_data')
      assert_response 200

      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_nil
    end
  end

  context 'journey_data authorization and privilege tests' do
    let(:test_ticket) { create_ticket }
    let(:auth_journey_fields) do
      [
        { 'field_label' => 'Employee Name', 'field_value' => 'Jane Doe', 'field_type' => 1001, 'form_name' => 'Employee Form' },
        { 'field_label' => 'Department', 'field_value' => 'IT', 'field_type' => 1001, 'form_name' => 'Employee Form' }
      ]
    end

    before do
      allow(Account.current).to receive(:journeys_enabled?).and_return(true)
      allow(Journeys::JourneyService).to receive(:new).and_return(mock_journey_service)
      allow(mock_journey_service).to receive(:get_journey_data_response).and_return(auth_journey_fields)
    end

    it 'allows journey_data access with view_tickets privilege TC-61799997' do
      role = create_role(name: 'Viewer', privilege_list: %w(view_tickets manage_tickets), modules_scope: { 'tickets_scope' => '0' })
      test_agent = add_agent(@account, active: 1, role_ids: [role.id])
      login_as(test_agent)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(test_agent.single_access_token, 'X')

      get :show, controller_params(id: test_ticket.display_id, include: 'journey_data')

      assert_response 200
      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_present
      expect(result['ticket']['journey_data']).to be_an(Array)
      expect(result['ticket']['journey_data'].first['form_name']).to eq('Employee Form')
      expect(result['ticket']['journey_data'].first['fields']['Employee Name']).to eq('Jane Doe')
    end

    it 'denies journey_data access when ticket is not accessible TC-61799990 TC-61799974' do
      role = create_role(name: 'Limited', privilege_list: %w(view_tickets), modules_scope: { 'tickets_scope' => '1' })
      test_agent = add_agent(@account, active: 1, role_ids: [role.id])
      login_as(test_agent)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(test_agent.single_access_token, 'X')

      other_agent = add_agent(@account, active: 1)
      restricted_ticket = create_ticket(responder_id: other_agent.id)

      get :show, controller_params(id: restricted_ticket.display_id, include: 'journey_data')

      expect(response.status).to be_in([403, 404])
    end

    it 'allows journey_data access with manage_tickets privilege' do
      role = create_role(name: 'Manager', privilege_list: %w(view_tickets manage_tickets), modules_scope: { 'tickets_scope' => '0' })
      test_agent = add_agent(@account, active: 1, role_ids: [role.id])
      login_as(test_agent)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(test_agent.single_access_token, 'X')

      get :show, controller_params(id: test_ticket.display_id, include: 'journey_data')

      assert_response 200
      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_present
    end

    it 'allows journey_data for agent viewing ticket' do
      role = create_role(name: 'Agent Viewer', privilege_list: %w(view_tickets manage_tickets), modules_scope: { 'tickets_scope' => '0' })
      test_agent = add_agent(@account, active: 1, role_ids: [role.id])
      agent_ticket = create_ticket(responder_id: test_agent.id)
      login_as(test_agent)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(test_agent.single_access_token, 'X')

      get :show, controller_params(id: agent_ticket.display_id, include: 'journey_data')

      assert_response 200
      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_present
    end

    it 'journey_data follows same permissions as ticket access' do
      role = create_role(name: 'Ticket Viewer', privilege_list: %w(view_tickets manage_tickets), modules_scope: { 'tickets_scope' => '0' })
      test_agent = add_agent(@account, active: 1, role_ids: [role.id])
      login_as(test_agent)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(test_agent.single_access_token, 'X')

      get :show, controller_params(id: test_ticket.display_id, include: 'journey_data')
      journey_response_status = response.status

      get :show, controller_params(id: test_ticket.display_id)
      ticket_response_status = response.status

      expect(journey_response_status).to eq(ticket_response_status)
    end

    it 'allows journey_data access with manage_tickets privilege TC-61799989' do
      role = create_role(name: 'Manage Tickets', privilege_list: %w(view_tickets manage_tickets), modules_scope: { 'tickets_scope' => '0' })
      test_agent = add_agent(@account, active: 1, role_ids: [role.id])
      login_as(test_agent)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(test_agent.single_access_token, 'X')

      get :show, controller_params(id: test_ticket.display_id, include: 'journey_data')

      assert_response 200
      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_present
    end
  end

  context 'journey_data API integration with complex scenarios' do
    let(:sr_ticket) { create_ticket }

    before do
      allow(Account.current).to receive(:journeys_enabled?).and_return(true)
      allow(Journeys::JourneyService).to receive(:new).and_return(mock_journey_service)
    end

    it 'returns journey data from both initiator form and SR task form' do
      combined_journey_fields = [
        { 'field_label' => 'Employee Name', 'field_value' => 'Kevin Lee', 'field_type' => 1001, 'form_name' => 'Employee Onboarding Form' },
        { 'field_label' => 'Employee Email', 'field_value' => 'kevin.lee@company.com', 'field_type' => 1012, 'form_name' => 'Employee Onboarding Form' },
        { 'field_label' => 'Department', 'field_value' => 'Sales', 'field_type' => 1001, 'form_name' => 'Employee Onboarding Form' },
        { 'field_label' => 'Asset Type', 'field_value' => 'Desktop Computer', 'field_type' => 1002, 'form_name' => 'Asset Request Form' },
        { 'field_label' => 'Monitor Type', 'field_value' => 'Ultra-wide', 'field_type' => 1001, 'form_name' => 'Asset Request Form' },
        { 'field_label' => 'Accessories Needed', 'field_value' => 'Keyboard, Mouse', 'field_type' => 1001, 'form_name' => 'Asset Request Form' }
      ]
      allow(mock_journey_service).to receive(:get_journey_data_response).and_return(combined_journey_fields)

      get :show, controller_params(id: sr_ticket.display_id, include: 'journey_data')
      assert_response 200

      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_present
      expect(result['ticket']['journey_data']).to be_an(Array)
      expect(result['ticket']['journey_data'].length).to eq(2)

      onboarding_form = result['ticket']['journey_data'].find { |f| f['form_name'] == 'Employee Onboarding Form' }
      asset_form = result['ticket']['journey_data'].find { |f| f['form_name'] == 'Asset Request Form' }

      expect(onboarding_form['fields']['Employee Name']).to eq('Kevin Lee')
      expect(asset_form['fields']['Asset Type']).to eq('Desktop Computer')
    end

    it 'returns journey data with section fields' do
      section_journey_fields = [
        { 'field_label' => 'Full Name', 'field_value' => 'Laura Martinez', 'field_type' => 1001, 'form_name' => 'Employee Details Form' },
        { 'field_label' => 'Employee ID', 'field_value' => 'EMP55555', 'field_type' => 1001, 'form_name' => 'Employee Details Form' },
        { 'field_label' => 'Position', 'field_value' => 'Product Manager', 'field_type' => 1001, 'form_name' => 'Employee Details Form' },
        { 'field_label' => 'Device Type', 'field_value' => 'Laptop', 'field_type' => 1002, 'form_name' => 'Employee Details Form' },
        { 'field_label' => 'VPN Access', 'field_value' => 'Yes', 'field_type' => 1005, 'form_name' => 'Employee Details Form' }
      ]
      allow(mock_journey_service).to receive(:get_journey_data_response).and_return(section_journey_fields)

      get :show, controller_params(id: sr_ticket.display_id, include: 'journey_data')
      assert_response 200

      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_present
      expect(result['ticket']['journey_data']).to be_an(Array)

      form_fields = result['ticket']['journey_data'].first['fields']
      expect(form_fields['Full Name']).to eq('Laura Martinez')
      expect(form_fields['Device Type']).to eq('Laptop')
      expect(form_fields['VPN Access']).to eq('Yes')
    end

    it 'returns journey data with dynamic section fields' do
      dynamic_section_fields = [
        { 'field_label' => 'Primary Contact', 'field_value' => 'Nathan Gray', 'field_type' => 1001, 'form_name' => 'Contact Form' },
        { 'field_label' => 'Dependent Name [1]', 'field_value' => 'Olivia Gray', 'field_type' => 1001, 'form_name' => 'Contact Form' },
        { 'field_label' => 'Dependent Name [2]', 'field_value' => 'Liam Gray', 'field_type' => 1001, 'form_name' => 'Contact Form' },
        { 'field_label' => 'Emergency Contact [1]', 'field_value' => 'Patricia Gray', 'field_type' => 1001, 'form_name' => 'Emergency Contact Form' }
      ]
      allow(mock_journey_service).to receive(:get_journey_data_response).and_return(dynamic_section_fields)

      get :show, controller_params(id: sr_ticket.display_id, include: 'journey_data')
      assert_response 200

      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_present
      expect(result['ticket']['journey_data']).to be_an(Array)

      contact_form = result['ticket']['journey_data'].find { |f| f['form_name'] == 'Contact Form' }
      emergency_form = result['ticket']['journey_data'].find { |f| f['form_name'] == 'Emergency Contact Form' }

      expect(contact_form['fields']['Dependent Name [1]']).to eq('Olivia Gray')
      expect(contact_form['fields']['Dependent Name [2]']).to eq('Liam Gray')
      expect(emergency_form['fields']['Emergency Contact [1]']).to eq('Patricia Gray')
    end

    it 'returns journey data with attachment fields in sections' do
      attachment_field_type = ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
      journey_fields_with_attachments = [
        { 'field_label' => 'Employee Name', 'field_value' => 'Quinn Parker', 'field_type' => 1001, 'form_name' => 'Document Upload Form' },
        { 'field_label' => 'ID Proof', 'field_value' => [
          { 'id' => 501, 'name' => 'id_card.jpg', 'content_type' => 'image/jpeg', 'attachment_url' => '/attachments/id.jpg' }
        ], 'field_type' => attachment_field_type, 'form_name' => 'Document Upload Form' },
        { 'field_label' => 'Resume', 'field_value' => [
          { 'id' => 502, 'name' => 'resume.pdf', 'content_type' => 'application/pdf', 'attachment_url' => '/attachments/resume.pdf' }
        ], 'field_type' => attachment_field_type, 'form_name' => 'Document Upload Form' }
      ]
      allow(mock_journey_service).to receive(:get_journey_data_response).and_return(journey_fields_with_attachments)

      get :show, controller_params(id: sr_ticket.display_id, include: 'journey_data')
      assert_response 200

      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_present
      expect(result['ticket']['journey_data']).to be_an(Array)

      form_fields = result['ticket']['journey_data'].first['fields']
      expect(form_fields['Employee Name']).to eq('Quinn Parker')
      expect(form_fields['ID Proof']).to be_an(Array)
      expect(form_fields['ID Proof'].first['id']).to eq(501)
      expect(form_fields['Resume']).to be_an(Array)
      expect(form_fields['Resume'].first['id']).to eq(502)
    end

    it 'returns journey data with attachments in dynamic sections' do
      attachment_field_type = ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
      dynamic_with_attachments = [
        { 'field_label' => 'Applicant Name', 'field_value' => 'Rachel Stevens', 'field_type' => 1001, 'form_name' => 'Certification Form' },
        { 'field_label' => 'Certificate Name [1]', 'field_value' => 'PMP Certification', 'field_type' => 1001, 'form_name' => 'Certification Form' },
        { 'field_label' => 'Certificate File [1]', 'field_value' => [
          { 'id' => 601, 'name' => 'pmp_cert.pdf', 'content_type' => 'application/pdf', 'attachment_url' => '/attachments/pmp.pdf' }
        ], 'field_type' => attachment_field_type, 'form_name' => 'Certification Form' },
        { 'field_label' => 'Certificate Name [2]', 'field_value' => 'Scrum Master', 'field_type' => 1001, 'form_name' => 'Certification Form' },
        { 'field_label' => 'Certificate File [2]', 'field_value' => [
          { 'id' => 602, 'name' => 'scrum_cert.pdf', 'content_type' => 'application/pdf', 'attachment_url' => '/attachments/scrum.pdf' }
        ], 'field_type' => attachment_field_type, 'form_name' => 'Certification Form' }
      ]
      allow(mock_journey_service).to receive(:get_journey_data_response).and_return(dynamic_with_attachments)

      get :show, controller_params(id: sr_ticket.display_id, include: 'journey_data')
      assert_response 200

      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_present
      expect(result['ticket']['journey_data']).to be_an(Array)

      form_fields = result['ticket']['journey_data'].first['fields']
      expect(form_fields['Certificate Name [1]']).to eq('PMP Certification')
      expect(form_fields['Certificate File [1]']).to be_an(Array)
      expect(form_fields['Certificate File [1]'].first['id']).to eq(601)
      expect(form_fields['Certificate Name [2]']).to eq('Scrum Master')
      expect(form_fields['Certificate File [2]']).to be_an(Array)
    end

    it 'returns comprehensive journey data with all field types combined' do
      attachment_field_type = ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
      comprehensive_fields = [
        { 'field_label' => 'Requester Name', 'field_value' => 'Samuel Brooks', 'field_type' => 1001, 'form_name' => 'Employee Onboarding Form' },
        { 'field_label' => 'Requester Email', 'field_value' => 'samuel@company.com', 'field_type' => 1012, 'form_name' => 'Employee Onboarding Form' },
        { 'field_label' => 'ID Document', 'field_value' => [
          { 'id' => 701, 'name' => 'passport.pdf', 'content_type' => 'application/pdf', 'attachment_url' => '/attachments/passport.pdf' }
        ], 'field_type' => attachment_field_type, 'form_name' => 'Employee Onboarding Form' },
        { 'field_label' => 'Software [1]', 'field_value' => 'Tableau', 'field_type' => 1001, 'form_name' => 'Employment History Form' },
        { 'field_label' => 'Previous Job [1]', 'field_value' => 'Data Corp', 'field_type' => 1001, 'form_name' => 'Employment History Form' },
        { 'field_label' => 'Reference Letter [1]', 'field_value' => [
          { 'id' => 801, 'name' => 'reference_1.pdf', 'content_type' => 'application/pdf', 'attachment_url' => '/attachments/ref1.pdf' }
        ], 'field_type' => attachment_field_type, 'form_name' => 'Employment History Form' }
      ]
      allow(mock_journey_service).to receive(:get_journey_data_response).and_return(comprehensive_fields)

      get :show, controller_params(id: sr_ticket.display_id, include: 'journey_data')
      assert_response 200

      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_present
      expect(result['ticket']['journey_data']).to be_an(Array)
      expect(result['ticket']['journey_data'].length).to eq(2)

      onboarding_form = result['ticket']['journey_data'].find { |f| f['form_name'] == 'Employee Onboarding Form' }
      history_form = result['ticket']['journey_data'].find { |f| f['form_name'] == 'Employment History Form' }

      expect(onboarding_form['fields']['Requester Name']).to eq('Samuel Brooks')
      expect(onboarding_form['fields']['ID Document']).to be_an(Array)
      expect(onboarding_form['fields']['ID Document'].first['id']).to eq(701)

      expect(history_form['fields']['Software [1]']).to eq('Tableau')
      expect(history_form['fields']['Reference Letter [1]']).to be_an(Array)
      expect(history_form['fields']['Reference Letter [1]'].first['id']).to eq(801)
    end

    it 'handles journey data authorization with complex fields' do
      complex_fields = [
        { 'field_label' => 'Manager', 'field_value' => 'William Turner', 'field_type' => 1001, 'form_name' => 'Team Form' },
        { 'field_label' => 'Team Member [1]', 'field_value' => 'Xavier Young', 'field_type' => 1001, 'form_name' => 'Team Form' },
        { 'field_label' => 'Team Member [2]', 'field_value' => 'Yolanda King', 'field_type' => 1001, 'form_name' => 'Team Form' }
      ]
      allow(mock_journey_service).to receive(:get_journey_data_response).and_return(complex_fields)

      role = create_role(name: 'View Tickets', privilege_list: %w(view_tickets manage_tickets), modules_scope: { 'tickets_scope' => '0' })
      test_agent = add_agent(@account, active: 1, role_ids: [role.id])
      login_as(test_agent)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(test_agent.single_access_token, 'X')

      get :show, controller_params(id: sr_ticket.display_id, include: 'journey_data')
      assert_response 200

      result = parse_response(@response.body)
      expect(result['ticket']['journey_data']).to be_present
      expect(result['ticket']['journey_data']).to be_an(Array)

      form_fields = result['ticket']['journey_data'].first['fields']
      expect(form_fields['Manager']).to eq('William Turner')
      expect(form_fields['Team Member [1]']).to eq('Xavier Young')
    end
  end
end
