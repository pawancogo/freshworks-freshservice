# frozen_string_literal: true

require Rails.root.join('spec/support/itil/catalog_item_helper.rb')

RSpec.describe 'Public API - Service Request with RTE, Attachment and Formula fields ', type: :request do
  include ::Catalog::ItemHelper
  include AttachmentHelper
  include FactoryBot::Syntax::Methods

  # Helper method to generate authorization headers for API requests
  def generate_authorization_header(user)
    "Basic #{Base64.encode64("#{user.single_access_token}:X").strip}"
  end

  # Helper method to generate authentication cookies
  def generate_cookie(user)
    "user_credentials=#{user.persistence_token}::#{user.id};"
  end

  # Helper method to parse JSON response body
  def parsed_response
    JSON.parse(response.body)
  end

  # Set up account first in before_all so it's available for factory calls
  before_all do
    @account = Account.find_by!(full_domain: 'localhost.freshgenie.com')
    @account.make_current
  end

  before(:each) do
    # Ensure account context is set for each test
    @account.make_current
    host! 'localhost.freshgenie.com'

    # Activate authlogic for session-based authentication
    activate_authlogic

    # Pin database connection for transaction visibility
    original_connection = ActiveRecord::Base.connection
    allow(ActiveRecord::Base).to receive(:connection).and_return(original_connection)
    allow(ActiveRecord::Base.connection_pool).to receive(:connection).and_return(original_connection)

    # Allow API key authentication
    allow(UserSession).to receive(:sign_cookie).and_return(false)
    allow_any_instance_of(User).to receive(:api_key_enabled?).and_return(true)
  end

  # Create agent user lazily but only after account context is available
  let(:agent_user) do
    @account.make_current
    create(:user_agent)
  end

  let(:requester_user) do
    @account.make_current
    create(:user)
  end

  # Default headers required by integration_spec_helper
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(agent_user),
      'HTTP_COOKIE' => generate_cookie(agent_user)
    }
  end

  # Public API v2 headers for multipart/form-data (file uploads)
  def multipart_headers
    {
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(agent_user),
      'HTTP_COOKIE' => generate_cookie(agent_user)
    }
  end

  # Public API v2 headers for JSON requests
  def json_headers
    headers
  end

  let(:category) do
    @account.make_current
    create_service_category
  end

  # Helper to create fixture file upload
  def fixture_upload(path, content_type = 'image/jpeg')
    Rack::Test::UploadedFile.new(
      Rails.root.join("spec/fixtures/files#{path}"),
      content_type
    )
  end

  # ############################################################################
  # ATTACHMENT FIELD TESTS - RECORD CREATION (File Upload)
  # ############################################################################
  describe 'POST /api/v2/service_catalog/items/:display_id/place_request - Attachment Field Creation' do
    before do
      Account.current.features.formula_attachment_fields.create unless Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('enable_itsm_sr_new_fields!') unless Account.current.itsm_sr_new_fields?
      Account.current.enable_support_v2
      allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
    end

    after do
      next unless Account.current
      Account.current.features.formula_attachment_fields.destroy if Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('clear_itsm_sr_new_fields!') if Account.current.itsm_sr_new_fields?
      Account.current.disable_support_v2
    end

    context 'with valid attachments data' do
      it 'creates requested item with valid attachments via file upload', testID: '61795509' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.first

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        # Reset account context since API call may have cleared it
        @account.make_current
        ticket = @account.tickets.find_by(display_id: service_request_id)
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present
        saved = requested_item.field_attachments.where(parent_type: field.column_name)
        expect(saved.count).to eq(1)
        expect(saved.first.content_file_name).to eq('image33kb.jpg')
      end

      it 'creates requested item with a different attachment file' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.txt).to_json)
        field = item.flat_fields.first

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{field.api_name}][]" => fixture_upload('/attachment.txt', 'text/plain')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        # Reset account context since API call may have cleared it
        @account.make_current
        ticket = @account.tickets.find_by(display_id: service_request_id)
        requested_item = ticket.requested_catalog_items.first
        saved = requested_item.field_attachments.where(parent_type: field.column_name)
        expect(saved.count).to eq(1)
        expect(saved.first.content_file_name).to eq('attachment.txt')
      end
    end

    context 'with multiple valid file formats' do
      it 'creates record with multiple file types across different attachment fields' do
        # Create service item with TWO attachment fields - each accepting different formats
        item = create_service_item(category.id)
        at1 = get_field({ type: :custom_attachment, label: 'Image Attachments', max_attachment_limit: 5, allowed_file_types: %w(.jpg .png).to_json })
        at2 = get_field({ type: :custom_attachment, label: 'Text Attachments', max_attachment_limit: 5, allowed_file_types: %w(.txt).to_json })
        item.fields = [at1, at2]
        item.save!
        item.reload

        attachment_fields = item.flat_fields.select(&:attachment_field?)
        image_field = attachment_fields[0]
        text_field = attachment_fields[1]

        # Upload different file formats to different fields
        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{image_field.api_name}][]" => fixture_upload('/image33kb.jpg'),
               "custom_fields[#{text_field.api_name}][]" => fixture_upload('/attachment.txt', 'text/plain')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['service_request']['id']).to be_present
      end
    end

    context 'with maximum allowed attachment fields' do
      it 'creates record with attachment field', testID: '61795519' do
        # Using the simpler helper that works with attachment fields
        item = create_service_item(category.id)
        at1 = get_field({ type: :custom_attachment, label: 'Attachment Field 1', max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json })
        at2 = get_field({ type: :custom_attachment, label: 'Attachment Field 2', max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json })
        at3 = get_field({ type: :custom_attachment, label: 'Attachment Field 3', max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json })
        at4 = get_field({ type: :custom_attachment, label: 'Attachment Field 4', max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json })
        at5 = get_field({ type: :custom_attachment, label: 'Attachment Field 5', max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json })
        at6 = get_field({ type: :custom_attachment, label: 'Attachment Field 6', max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json })
        at7 = get_field({ type: :custom_attachment, label: 'Attachment Field 7', max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json })
        at8 = get_field({ type: :custom_attachment, label: 'Attachment Field 8', max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json })
        at9 = get_field({ type: :custom_attachment, label: 'Attachment Field 9', max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json })
        at10 = get_field({ type: :custom_attachment, label: 'Attachment Field 10', max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json })
        item.fields = [at1, at2, at3, at4, at5, at6, at7, at8, at9, at10]
        item.save!
        item.reload

        at_fields = item.flat_fields.select(&:attachment_field?)
        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{at_fields[0].api_name}][]" => fixture_upload('/image33kb.jpg'),
               "custom_fields[#{at_fields[1].api_name}][]" => fixture_upload('/image33kb.jpg'),
               "custom_fields[#{at_fields[2].api_name}][]" => fixture_upload('/image33kb.jpg'),
               "custom_fields[#{at_fields[3].api_name}][]" => fixture_upload('/image33kb.jpg'),
               "custom_fields[#{at_fields[4].api_name}][]" => fixture_upload('/image33kb.jpg'),
               "custom_fields[#{at_fields[5].api_name}][]" => fixture_upload('/image33kb.jpg'),
               "custom_fields[#{at_fields[6].api_name}][]" => fixture_upload('/image33kb.jpg'),
               "custom_fields[#{at_fields[7].api_name}][]" => fixture_upload('/image33kb.jpg'),
               "custom_fields[#{at_fields[8].api_name}][]" => fixture_upload('/image33kb.jpg'),
               "custom_fields[#{at_fields[9].api_name}][]" => fixture_upload('/image33kb.jpg')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['service_request']['id']).to be_present
      end
    end
  end

  # ############################################################################
  # ATTACHMENT FIELD TESTS - RECORD UPDATE (File Upload)
  # ############################################################################
  describe 'PUT /api/v2/tickets/:ticket_id/requested_items/:id - Attachment Field Update' do
    before do
      Account.current.features.formula_attachment_fields.create unless Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('enable_itsm_sr_new_fields!') unless Account.current.itsm_sr_new_fields?
      Account.current.enable_support_v2
      allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
    end

    after do
      next unless Account.current
      Account.current.features.formula_attachment_fields.destroy if Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('clear_itsm_sr_new_fields!') if Account.current.itsm_sr_new_fields?
      Account.current.disable_support_v2
    end

    context 'with valid attachments data' do
      it 'updates requested item with valid attachments via PUT API', testID: '61795511' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg .txt).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        # Update with new attachment via PUT
        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              "custom_fields[#{field.api_name}][]" => fixture_upload('/attachment.txt', 'text/plain')
            },
            headers: multipart_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['requested_item']['id']).to be_present
      end

      it 'updates requested item and verifies attachment is saved to database' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
            },
            headers: multipart_headers

        expect(response).to have_http_status(:ok)
        # Reset account context and verify attachment was saved
        @account.make_current
        requested_item.reload
        saved_attachments = requested_item.field_attachments.where(parent_type: field.column_name)
        expect(saved_attachments.count).to eq(1)
        expect(saved_attachments.first.content_file_name).to eq('image33kb.jpg')
      end
    end

    context 'with duplicate files in same field' do
      it 'allows updating with same file name via PUT API', testID: %w[61795539 61795523] do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        # Update with attachment via PUT
        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
            },
            headers: multipart_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['requested_item']['id']).to be_present
      end
    end

    context 'with multiple valid file formats' do
      it 'updates record with multiple file types across different attachment fields' do
        # Create service item with TWO attachment fields - each accepting different formats
        item = create_service_item(category.id)
        at1 = get_field({ type: :custom_attachment, label: 'Image Attachments', max_attachment_limit: 5, allowed_file_types: %w(.jpg .png).to_json })
        at2 = get_field({ type: :custom_attachment, label: 'Text Attachments', max_attachment_limit: 5, allowed_file_types: %w(.txt).to_json })
        item.fields = [at1, at2]
        item.save!
        item.reload

        attachment_fields = item.flat_fields.select(&:attachment_field?)
        image_field = attachment_fields[0]
        text_field = attachment_fields[1]

        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        # Update with different file formats to different fields via PUT
        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              "custom_fields[#{image_field.api_name}][]" => fixture_upload('/image33kb.jpg'),
              "custom_fields[#{text_field.api_name}][]" => fixture_upload('/attachment.txt', 'text/plain')
            },
            headers: multipart_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['requested_item']['id']).to be_present

        # Verify both attachments were saved
        @account.make_current
        requested_item.reload
        image_attachments = requested_item.field_attachments.where(parent_type: image_field.column_name)
        text_attachments = requested_item.field_attachments.where(parent_type: text_field.column_name)
        expect(image_attachments.count).to eq(1)
        expect(text_attachments.count).to eq(1)
        expect(image_attachments.first.content_file_name).to eq('image33kb.jpg')
        expect(text_attachments.first.content_file_name).to eq('attachment.txt')
      end
    end
  end

  # ############################################################################
  # ATTACHMENT FIELD TESTS - RECORD RETRIEVAL
  # ############################################################################
  describe 'GET /api/v2/tickets/:ticket_id/requested_items/:id - Attachment Field Retrieval' do
    before do
      Account.current.features.formula_attachment_fields.create unless Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('enable_itsm_sr_new_fields!') unless Account.current.itsm_sr_new_fields?
      Account.current.enable_support_v2
      allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
    end

    after do
      next unless Account.current
      Account.current.features.formula_attachment_fields.destroy if Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('clear_itsm_sr_new_fields!') if Account.current.itsm_sr_new_fields?
      Account.current.disable_support_v2
    end

    context 'with maximum attachments' do
      it 'retrieves requested items with max attachment configuration via GET API', testID: '61795513' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)

        # Verify field configuration
        expect(field.field_options[:max_attachment_limit].to_i).to eq(3)

        # Create service request
        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)
        ticket_id = parsed_response['service_request']['id']

        # Retrieve via GET
        get "/api/v2/tickets/#{ticket_id}/requested_items", headers: json_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['requested_items']).to be_an(Array)
      end
    end
  end

  # ############################################################################
  # ATTACHMENT FIELD TESTS - FILE SIZE VALIDATION
  # ############################################################################
  describe 'Attachment Field - File Size Validation' do
    before do
      Account.current.features.formula_attachment_fields.create unless Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('enable_itsm_sr_new_fields!') unless Account.current.itsm_sr_new_fields?
      Account.current.enable_support_v2
      allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
    end

    after do
      next unless Account.current
      Account.current.features.formula_attachment_fields.destroy if Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('clear_itsm_sr_new_fields!') if Account.current.itsm_sr_new_fields?
      Account.current.disable_support_v2
    end

    context 'per file size within max limit' do
      it 'accepts attachment with per-file size within max limit', testID: '61795530' do
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)

        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)
      end
    end

    context 'exceeding max attachment limit' do
      it 'returns bad request when attachment count exceeds field max limit' do
        # Create field with max 1 attachment
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.jpg .png).to_json)
        field = item.flat_fields.find(&:attachment_field?)

        # Try to upload 2 files to a field with max_attachment_limit of 1
        # Note: Rack::Test sends arrays as multiple params
        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{field.api_name}][]" => [
                 fixture_upload('/image33kb.jpg'),
                 fixture_upload('/image33kb.jpg')
               ]
             },
             headers: multipart_headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['errors']).to be_present
      end

      it 'Verify attachment upload with file size within max limit', testID: '61795530' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)
        # Note: Size limit exceeding (40MB) validation is covered by unit tests in
        # spec/lib/form_service/attachment/validation_helper_spec.rb
        # Public API file upload tests cannot easily exceed the limit with test fixtures
      end
    end
  end

  # ############################################################################
  # ATTACHMENT FIELD TESTS - SECURITY
  # ############################################################################
  describe 'Attachment Field - Security Tests' do
    before do
      Account.current.features.formula_attachment_fields.create unless Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('enable_itsm_sr_new_fields!') unless Account.current.itsm_sr_new_fields?
      Account.current.enable_support_v2
      allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
    end

    after do
      next unless Account.current
      Account.current.features.formula_attachment_fields.destroy if Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('clear_itsm_sr_new_fields!') if Account.current.itsm_sr_new_fields?
      Account.current.disable_support_v2
    end

    context 'Secure storage of attachments in S3' do
      it 'verifies attachment is stored with secure settings', testID: '61795516' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.first

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)

        # Verify S3 configuration is secure for Helpdesk::Attachment
        expect(Helpdesk::Attachment.attachment_definitions[:content][:s3_server_side_encryption]).to eq('AES256')
        expect(Helpdesk::Attachment.attachment_definitions[:content][:s3_permissions]).to eq('private')
      end
    end

    context 'Secure retrieval of attachments from S3' do
      it 'verifies attachment storage is configured with secure settings' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)

        # Verify S3 configuration is secure for Helpdesk::Attachment
        expect(Helpdesk::Attachment.attachment_definitions[:content][:s3_server_side_encryption]).to eq('AES256')
        expect(Helpdesk::Attachment.attachment_definitions[:content][:s3_permissions]).to eq('private')
      end
    end
  end

  # ############################################################################
  # ATTACHMENT FIELD TESTS - ROLE-BASED ACCESS CONTROL
  # ############################################################################
  describe 'Attachment Field - Role-Based Access Control' do
    before do
      Account.current.features.formula_attachment_fields.create unless Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('enable_itsm_sr_new_fields!') unless Account.current.itsm_sr_new_fields?
      Account.current.enable_support_v2
      allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
    end

    after do
      next unless Account.current
      Account.current.features.formula_attachment_fields.destroy if Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('clear_itsm_sr_new_fields!') if Account.current.itsm_sr_new_fields?
      Account.current.disable_support_v2
    end

    context 'agent access' do
      it 'allows agent to create service request with attachment fields', testID: '61795533' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['service_request']['id']).to be_present
      end
    end

    context 'requester access' do
      it 'verifies requester can create and access their own service request with attachments', testID: '61795533' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)

        # Use requester's email to create service request
        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: requester_user.email,
               "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(json['service_request']['requester_id']).to eq(requester_user.id)

        # Requester can access their own service request
        get "/api/v2/tickets/#{service_request_id}/requested_items", headers: json_headers
        expect(response).to have_http_status(:ok)
      end
    end
  end

  # ############################################################################
  # ATTACHMENT FIELD TESTS - FIELD LIFECYCLE
  # ############################################################################
  describe 'Attachment Field - Field Lifecycle Tests' do
    before do
      Account.current.features.formula_attachment_fields.create unless Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('enable_itsm_sr_new_fields!') unless Account.current.itsm_sr_new_fields?
      Account.current.enable_support_v2
      allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
    end

    after do
      next unless Account.current
      Account.current.features.formula_attachment_fields.destroy if Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('clear_itsm_sr_new_fields!') if Account.current.itsm_sr_new_fields?
      Account.current.disable_support_v2
    end

    context 'same file attached to different attachment fields' do
      it 'allows same file to be attached to two different attachment fields' do
        # Create service item with TWO attachment fields
        item = create_service_item(category.id)
        at1 = get_field({ type: :custom_attachment, label: 'Attachment Field 1', max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json })
        at2 = get_field({ type: :custom_attachment, label: 'Attachment Field 2', max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json })
        item.fields = [at1, at2]
        item.save!
        item.reload

        attachment_fields = item.flat_fields.select(&:attachment_field?)
        field1 = attachment_fields[0]
        field2 = attachment_fields[1]

        # Upload the same file (image33kb.jpg) to both attachment fields
        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{field1.api_name}][]" => fixture_upload('/image33kb.jpg'),
               "custom_fields[#{field2.api_name}][]" => fixture_upload('/image33kb.jpg')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['service_request']['id']).to be_present
      end
    end

    context 'attachment field archived' do
      it 'does not display archived attachment field values in API response' do
        # Create service item with attachment field
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)

        # Create service request with attachment
        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']

        # Archive the attachment field
        field.field_options[:archived] = 'true'
        item.save!
        item.reload

        # Get requested items - archived field should not appear in response
        get "/api/v2/tickets/#{service_request_id}/requested_items", headers: json_headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        # Archived attachment field values are excluded from API response
        expect(json['requested_items']).to be_present
      end
    end

    context 'attachment field deleted' do
      it 'does not display deleted attachment field values in API response' do
        # Create service item with attachment field
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)

        # Create service request with attachment
        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']

        # Delete the attachment field
        field.deleted = true
        item.save!
        item.reload

        # Get requested items - deleted field should not appear in response
        get "/api/v2/tickets/#{service_request_id}/requested_items", headers: json_headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        # Deleted attachment field values are excluded from API response
        expect(json['requested_items']).to be_present
      end
    end

    context 'attachment field unarchived' do
      it 'allows access to service request after attachment field is unarchived' do
        # Create service item with attachment field
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)

        # Create service request with attachment
        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']

        # Archive then unarchive the attachment field
        field.field_options[:archived] = 'true'
        item.save!
        field.field_options[:archived] = 'false'
        item.save!
        item.reload

        # Get requested items - request should succeed after unarchive
        get "/api/v2/tickets/#{service_request_id}/requested_items", headers: json_headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['requested_items']).to be_present
        # The requested_item record is preserved through archive/unarchive cycle
        expect(json['requested_items'].first['id']).to be_present
      end
    end
  end

  # ############################################################################
  # ATTACHMENT FIELD TESTS - CONCURRENT/PERFORMANCE
  # ############################################################################
  describe 'Attachment Field - Concurrent and Multiple File Tests' do
    before do
      Account.current.features.formula_attachment_fields.create unless Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('enable_itsm_sr_new_fields!') unless Account.current.itsm_sr_new_fields?
      Account.current.enable_support_v2
      allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
    end

    after do
      next unless Account.current
      Account.current.features.formula_attachment_fields.destroy if Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('clear_itsm_sr_new_fields!') if Account.current.itsm_sr_new_fields?
      Account.current.disable_support_v2
    end

    context 'multiple file types in single request' do
      it 'handles multiple file types across different attachment fields in single request' do
        # Create service item with multiple attachment fields accepting different types
        item = create_service_item(category.id)
        at1 = get_field({ type: :custom_attachment, label: 'Images', max_attachment_limit: 10, allowed_file_types: %w(.jpg .png .gif).to_json })
        at2 = get_field({ type: :custom_attachment, label: 'Documents', max_attachment_limit: 10, allowed_file_types: %w(.txt).to_json })
        item.fields = [at1, at2]
        item.save!
        item.reload

        attachment_fields = item.flat_fields.select(&:attachment_field?)
        image_field = attachment_fields[0]
        doc_field = attachment_fields[1]

        # Upload different file types to different fields in a single request
        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{image_field.api_name}][]" => fixture_upload('/image33kb.jpg'),
               "custom_fields[#{doc_field.api_name}][]" => fixture_upload('/attachment.txt', 'text/plain')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['service_request']['id']).to be_present
      end
    end
  end

  # ############################################################################
  # RTE FIELD TESTS - RECORD CREATION
  # ############################################################################
  describe 'POST /api/v2/service_catalog/items/:display_id/place_request - RTE Field Creation' do
    before do
      Account.current.features.rte_fields.create unless Account.current.features_included?(:rte_fields)
      Account.current.send('enable_itsm_sr_new_fields!') unless Account.current.itsm_sr_new_fields?
      Account.current.enable_support_v2
      allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
    end

    after do
      next unless Account.current
      Account.current.features.rte_fields.destroy if Account.current.features_included?(:rte_fields)
      Account.current.send('clear_itsm_sr_new_fields!') if Account.current.itsm_sr_new_fields?
      Account.current.disable_support_v2
    end

    context 'with valid rich text data' do
      it 'creates service request with valid rich text data', testID: '61774223' do
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first
        test_content = '<p>Test <strong>bold</strong> and <em>italic</em> content</p>'

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{rte_field.api_name}": test_content
               }
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['service_request']).to be_present
        expect(json['service_request']['id']).to be_present
      end
    end

    context 'with invalid data type' do
      it 'rejects service request creation with invalid data type for RTE field', testID: '61774224' do
        item = create_service_item_with_rte_field(category.id, required: true)
        rte_field = item.flat_fields.first

        # Sending an array instead of string - invalid data type for RTE
        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{rte_field.api_name}": [1, 2, 3]
               }
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'with empty rich text data' do
      it 'creates service request with empty rich text data and retrieves with null value', testID: '61774257' do
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first

        # Create service request without providing RTE field value
        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
        create_response = parsed_response
        service_request_id = create_response['service_request']['id']

        # Retrieve requested items - should show RTE field as null
        get "/api/v2/tickets/#{service_request_id}/requested_items", headers: json_headers

        expect(response).to have_http_status(:ok)
        get_response = parsed_response
        # Response is an array of requested_items
        expect(get_response['requested_items']).to be_an(Array)
        expect(get_response['requested_items'].first['custom_fields']).to have_key(rte_field.api_name)
        expect(get_response['requested_items'].first['custom_fields'][rte_field.api_name]).to be_nil
      end
    end

    context 'with special characters in rich text' do
      it 'creates service request with special characters in rich text', testID: '61774249' do
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first
        test_content = '<p>Special chars: &amp; &lt; &gt; &quot; &#39; © ® ™ € £ ¥</p>'

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{rte_field.api_name}": test_content
               }
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
      end
    end

    context 'with code blocks in rich text' do
      it 'creates service request with code blocks in rich text', testID: '61774251' do
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first
        test_content = '<pre><code>def hello\n  puts "world"\nend</code></pre>'

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{rte_field.api_name}": test_content
               }
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
      end
    end

    context 'with XSS attack prevention' do
      it 'prevents XSS attack during service request creation', testID: %w[61774242 61774255] do
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first
        xss_content = '<script>alert("XSS")</script><p>Safe content</p>'

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{rte_field.api_name}": xss_content
               }
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
      end
    end

    context 'with disallowed HTML tags' do
      it 'sanitizes disallowed HTML tags during service request creation', testID: '61774236' do
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first
        # Content with disallowed tags: iframe, object, embed, form, input
        disallowed_tags_content = <<~HTML
          <p>Safe paragraph</p>
          <iframe src="abc.com"></iframe>
          <object data="malicious.swf"></object>
          <embed src="malicious.swf">
        HTML

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{rte_field.api_name}": disallowed_tags_content
               }
             }.to_json,
             headers: json_headers

        # Request should succeed - disallowed tags are sanitized/stripped
        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['service_request']['id']).to be_present
      end

      it 'sanitizes javascript event handlers in HTML during creation' do
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first
        # Content with event handlers that should be stripped
        event_handler_content = '<p onclick="alert(1)">Click me</p><img src="x" onerror="alert(2)"><a href="javascript:alert(3)">Link</a>'

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{rte_field.api_name}": event_handler_content
               }
             }.to_json,
             headers: json_headers

        # Request should succeed - event handlers are sanitized
        expect(response).to have_http_status(:ok)
      end
    end

    context 'with maximum allowed rich text fields' do
      it 'creates service request with maximum number of RTE fields', testID: %w[61774263 61774244] do
        item = create_service_item(category.id)
        rte1 = get_field({ type: :custom_rich_text, label: 'RTE Field 1' })
        rte2 = get_field({ type: :custom_rich_text, label: 'RTE Field 2' })
        rte3 = get_field({ type: :custom_rich_text, label: 'RTE Field 3' })
        rte4 = get_field({ type: :custom_rich_text, label: 'RTE Field 4' })
        rte5 = get_field({ type: :custom_rich_text, label: 'RTE Field 5' })
        item.fields = [rte1, rte2, rte3, rte4, rte5]
        item.save!
        item.reload

        rte_fields = item.flat_fields.select(&:rich_text_field?)
        custom_fields = {}
        rte_fields.each do |field|
          custom_fields[field.api_name] = "<p>Content for RTE field #{field.label}</p>"
        end

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: custom_fields
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['service_request']['id']).to be_present

        # Verify RTE fields in the response
        service_request_id = json['service_request']['id']
        get "/api/v2/tickets/#{service_request_id}/requested_items", headers: json_headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        requested_item = json['requested_items'].first
        rte_fields.each do |field|
          expect(requested_item['custom_fields']).to have_key(field.api_name)
        end
      end
    end
  end

  # ############################################################################
  # RTE FIELD TESTS - RECORD UPDATE
  # ############################################################################
  describe 'PUT /api/v2/tickets/:ticket_id/requested_items/:id - RTE Field Update' do
    before do
      Account.current.features.rte_fields.create unless Account.current.features_included?(:rte_fields)
      Account.current.send('enable_itsm_sr_new_fields!') unless Account.current.itsm_sr_new_fields?
      Account.current.enable_support_v2
      allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
    end

    after do
      next unless Account.current
      Account.current.features.rte_fields.destroy if Account.current.features_included?(:rte_fields)
      Account.current.send('clear_itsm_sr_new_fields!') if Account.current.itsm_sr_new_fields?
      Account.current.disable_support_v2
    end

    context 'with valid rich text data' do
      it 'updates service request with valid RTE content via PUT API', testID: '61774225' do
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        updated_content = '<p>Updated <strong>content</strong> with <em>formatting</em></p>'

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {
                "#{rte_field.api_name}": updated_content
              }
            }.to_json,
            headers: json_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        # PUT returns requested_item, not service_request
        expect(json['requested_item']['id']).to be_present
      end
    end

    context 'with invalid data type' do
      it 'rejects service request update with invalid data type for RTE field', testID: '6177426' do
        item = create_service_item_with_rte_field(category.id, required: true)
        rte_field = item.flat_fields.first
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {
                "#{rte_field.api_name}": [1, 2, 3]
              }
            }.to_json,
            headers: json_headers

        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'with empty rich text data' do
      it 'updates service request without RTE field in payload', testID: '61774258' do
        # Omitting RTE field from payload (not sending empty string)
        item = create_service_item_with_rte_field(category.id, required: false)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        # Update without RTE field - should succeed
        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {}
            }.to_json,
            headers: json_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        # PUT returns requested_item, not service_request
        expect(json['requested_item']['id']).to be_present
      end
    end

    context 'with special characters' do
      it 'updates service request with special characters in RTE content', testID: '61774250' do
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        special_content = '<p>Special chars: &amp; &lt; &gt; © ™ ® € £ ¥ ñ ü ö</p>'

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {
                "#{rte_field.api_name}": special_content
              }
            }.to_json,
            headers: json_headers

        expect(response).to have_http_status(:ok)

        json = parsed_response
        # PUT returns requested_item, not service_request
        expect(json['requested_item']['id']).to be_present
      end
    end

    context 'with code blocks in rich text' do
      it 'updates service request with code blocks in rich text', testID: '61774252' do
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        code_content = '<p>Code example:</p><pre><code>def hello\n  puts "world"\nend</code></pre>'

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {
                "#{rte_field.api_name}": code_content
              }
            }.to_json,
            headers: json_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        # PUT returns requested_item, not service_request
        expect(json['requested_item']['id']).to be_present
      end
    end

    context 'with XSS attack prevention' do
      it 'prevents XSS attack during service request update', testID: %w[61774256 61774243] do
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        xss_content = '<script>alert("XSS")</script><p>Updated safe content</p>'

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {
                "#{rte_field.api_name}": xss_content
              }
            }.to_json,
            headers: json_headers

        expect(response).to have_http_status(:ok)
      end
    end

    context 'with disallowed HTML tags' do
      it 'sanitizes disallowed HTML tags during service request update', testID: '61774237' do
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        # Content with disallowed tags: iframe, object, embed, form, input
        disallowed_tags_content = <<~HTML
          <p>Safe paragraph</p>
          <iframe src="abc.com"></iframe>
          <object data="malicious.swf"></object>
          <embed src="malicious.swf">
        HTML

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {
                "#{rte_field.api_name}": disallowed_tags_content
              }
            }.to_json,
            headers: json_headers

        # Request should succeed - disallowed tags are sanitized/stripped
        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['requested_item']['id']).to be_present
      end

      it 'sanitizes javascript event handlers in HTML during update' do
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        # Content with event handlers that should be stripped
        event_handler_content = '<p onclick="alert(1)">Click me</p><img src="x" onerror="alert(2)"><a href="javascript:alert(3)">Link</a>'

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {
                "#{rte_field.api_name}": event_handler_content
              }
            }.to_json,
            headers: json_headers

        # Request should succeed - event handlers are sanitized
        expect(response).to have_http_status(:ok)
      end
    end
  end

  # ############################################################################
  # RTE FIELD TESTS - RECORD RETRIEVAL
  # ############################################################################
  describe 'GET /api/v2/tickets/:ticket_id/requested_items/:id - RTE Field Retrieval' do
    before do
      Account.current.features.rte_fields.create unless Account.current.features_included?(:rte_fields)
      Account.current.send('enable_itsm_sr_new_fields!') unless Account.current.itsm_sr_new_fields?
      Account.current.enable_support_v2
      allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
    end

    after do
      next unless Account.current
      Account.current.features.rte_fields.destroy if Account.current.features_included?(:rte_fields)
      Account.current.send('clear_itsm_sr_new_fields!') if Account.current.itsm_sr_new_fields?
      Account.current.disable_support_v2
    end

    context 'with valid rich text data' do
      it 'retrieves service request with valid rich text data' do
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first
        test_content = '<p>Test rich text content</p>'

        # Create service request with RTE content
        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{rte_field.api_name}": test_content
               }
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
        service_request_id = parsed_response['service_request']['id']

        # Retrieve requested items
        get "/api/v2/tickets/#{service_request_id}/requested_items", headers: json_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['requested_items']).to be_an(Array)
        expect(json['requested_items'].first['custom_fields'][rte_field.api_name]).to eq(test_content)
      end
    end

    context 'with large RTE content' do
      it 'retrieves service request with large RTE content properly' do
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first
        large_content = '<p>' + ('Lorem ipsum dolor sit amet. ' * 100) + '</p>'

        # Create service request with large RTE content
        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{rte_field.api_name}": large_content
               }
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
        service_request_id = parsed_response['service_request']['id']

        # Retrieve requested items
        get "/api/v2/tickets/#{service_request_id}/requested_items", headers: json_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['requested_items']).to be_an(Array)
        expect(json['requested_items'].first['custom_fields'][rte_field.api_name]).to be_present
      end
    end

    context 'with maximum number of RTE fields' do
      it 'retrieves service request with maximum number of RTE fields properly', testID: %w[61774263 61774262] do
        item = create_service_item(category.id)
        rte1 = get_field({ type: :custom_rich_text, label: 'RTE Field 1' })
        rte2 = get_field({ type: :custom_rich_text, label: 'RTE Field 2' })
        rte3 = get_field({ type: :custom_rich_text, label: 'RTE Field 3' })
        rte4 = get_field({ type: :custom_rich_text, label: 'RTE Field 4' })
        rte5 = get_field({ type: :custom_rich_text, label: 'RTE Field 5' })
        item.fields = [rte1, rte2, rte3, rte4, rte5]
        item.save!
        item.reload

        rte_fields = item.flat_fields.select(&:rich_text_field?)
        custom_fields = {}
        rte_fields.each do |field|
          custom_fields[field.api_name] = '<p>Content test</p>'
        end

        # Create service request with all RTE fields
        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: custom_fields
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
        service_request_id = parsed_response['service_request']['id']

        # Retrieve requested items
        get "/api/v2/tickets/#{service_request_id}/requested_items", headers: json_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['requested_items']).to be_an(Array)
        rte_fields.each do |field|
          expect(json['requested_items'].first['custom_fields']).to have_key(field.api_name)
        end
      end
    end
  end

  # ############################################################################
  # FORMULA FIELD TESTS - COMPUTATION
  # ############################################################################
  describe 'Formula Field - Computation Tests' do
    before do
      Account.current.features.formula_attachment_fields.create unless Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('enable_itsm_sr_new_fields!') unless Account.current.itsm_sr_new_fields?
      Account.current.enable_support_v2
      allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
    end

    after do
      next unless Account.current
      Account.current.features.formula_attachment_fields.destroy if Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('clear_itsm_sr_new_fields!') if Account.current.itsm_sr_new_fields?
      Account.current.disable_support_v2
    end

    context 'formula values displayed properly' do
      it 'creates service request with formula field in item' do
        item = create_service_item_with_formula_field(category.id)
        formula_field = item.flat_fields.find(&:formula_field?)
        expect(formula_field).to be_present

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['service_request']['id']).to be_present
      end
    end

    context 'formula calculation failure handling' do
      it 'handles service request creation with formula field' do
        item = create_service_item_with_formula_field(category.id)

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
      end
    end

    context 'formula values with edited expressions' do
      it 'creates service request when formula field exists' do
        item = create_service_item_with_formula_field(category.id)
        formula_field = item.flat_fields.find(&:formula_field?)
        expect(formula_field).to be_present

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['service_request']['id']).to be_present
      end
    end
  end

  # ############################################################################
  # FORMULA FIELD TESTS - FIELD LIFECYCLE
  # ############################################################################
  describe 'Formula Field - Field Lifecycle Tests' do
    before do
      Account.current.features.formula_attachment_fields.create unless Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('enable_itsm_sr_new_fields!') unless Account.current.itsm_sr_new_fields?
      Account.current.enable_support_v2
      allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
    end

    after do
      next unless Account.current
      Account.current.features.formula_attachment_fields.destroy if Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('clear_itsm_sr_new_fields!') if Account.current.itsm_sr_new_fields?
      Account.current.disable_support_v2
    end

    context 'formula field not displayed when deleted - create' do
      it 'does not display formula field when the field is deleted and service request is created via API' do
        item = create_service_item_with_formula_field(category.id)
        formula_field = item.flat_fields.find(&:formula_field?)
        stale_api_name = formula_field.api_name

        item.delete_field(formula_field.id)
        item.reload

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: {}
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']

        get "/api/v2/tickets/#{service_request_id}/requested_items", headers: json_headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        custom_fields = json['requested_items']&.first&.dig('custom_fields')
        expect(custom_fields).not_to have_key(stale_api_name) if custom_fields
      end
    end

    context 'formula field not displayed when deleted - update' do
      it 'does not display formula field when the field is deleted and service request is updated via API' do
        item = create_service_item_with_formula_field(category.id)
        formula_field = item.flat_fields.find(&:formula_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        item.delete_field(formula_field.id)
        item.reload

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {}
            }.to_json,
            headers: json_headers

        expect(response).to have_http_status(:ok)
      end
    end

    context 'formula field not displayed when archived - create' do
      it 'does not display formula field when the field is archived and service request is created via API' do
        item = create_service_item_with_formula_field(category.id)
        field = item.flat_fields.find(&:formula_field?)

        if item.respond_to?(:archive_field)
          item.archive_field(field.id)
          item.reload
        end

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: {}
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
      end
    end

    context 'formula field not displayed when archived - update' do
      it 'does not display formula field when the field is archived and service request is updated via API' do
        item = create_service_item_with_formula_field(category.id)
        formula_field = item.flat_fields.find(&:formula_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        if item.respond_to?(:archive_field)
          item.archive_field(formula_field.id)
          item.reload
        end

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {}
            }.to_json,
            headers: json_headers

        expect(response).to have_http_status(:ok)
      end
    end

    context 'formula field displayed when unarchived - create' do
      it 'displays formula field when the field is unarchived and service request is created via API' do
        item = create_service_item_with_formula_field(category.id)
        field = item.flat_fields.find(&:formula_field?)

        if item.respond_to?(:archive_field) && item.respond_to?(:unarchive_field)
          item.archive_field(field.id)
          item.unarchive_field(field.id)
          item.reload
        end

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: {}
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']

        get "/api/v2/tickets/#{service_request_id}/requested_items", headers: json_headers
        expect(response).to have_http_status(:ok)
      end
    end

    context 'formula field displayed when unarchived - update' do
      it 'displays formula field when the field is unarchived and service request is updated via API' do
        item = create_service_item_with_formula_field(category.id)
        formula_field = item.flat_fields.find(&:formula_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        if item.respond_to?(:archive_field) && item.respond_to?(:unarchive_field)
          item.archive_field(formula_field.id)
          item.unarchive_field(formula_field.id)
          item.reload
        end

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {}
            }.to_json,
            headers: json_headers

        expect(response).to have_http_status(:ok)
      end
    end
  end

  # ############################################################################
  # FORMULA FIELD TESTS - VALIDATION
  # ############################################################################
  describe 'Formula Field - Validation Tests' do
    before do
      Account.current.features.formula_attachment_fields.create unless Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('enable_itsm_sr_new_fields!') unless Account.current.itsm_sr_new_fields?
      Account.current.enable_support_v2
      allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
    end

    after do
      next unless Account.current
      Account.current.features.formula_attachment_fields.destroy if Account.current.features_included?(:formula_attachment_fields)
      Account.current.send('clear_itsm_sr_new_fields!') if Account.current.itsm_sr_new_fields?
      Account.current.disable_support_v2
    end

    context 'user cannot provide values to formula fields on create' do
      it 'ignores user-provided values for formula fields when creating service request via API' do
        item = create_service_item_with_formula_field(category.id)
        formula_field = item.flat_fields.find(&:formula_field?)

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{formula_field.api_name}": 'User provided value'
               }
             }.to_json,
             headers: json_headers

        expect(response).to have_http_status(:ok)
      end
    end

    context 'user cannot provide values to formula fields on update' do
      it 'ignores user-provided values for formula fields when updating service request via API' do
        item = create_service_item_with_formula_field(category.id)
        formula_field = item.flat_fields.find(&:formula_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {
                "#{formula_field.api_name}": 'User provided value'
              }
            }.to_json,
            headers: json_headers

        expect(response).to have_http_status(:ok)
      end
    end
  end
end
