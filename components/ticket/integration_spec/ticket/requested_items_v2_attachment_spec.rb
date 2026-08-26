# frozen_string_literal: true

# Split from requested_items_v2_spec.rb: invalid attachment type on create/update (testIDs 61795510, 61795512).
# Those examples were removed from the main file; assertions use include('supported') for current API wording.
require Rails.root.join('spec/support/itil/catalog_item_helper.rb')

RSpec.describe 'Public API - Service Request attachment invalid type error message (v2)', type: :request do
  include ::Catalog::ItemHelper
  include AttachmentHelper
  include FactoryBot::Syntax::Methods

  def generate_authorization_header(user)
    "Basic #{Base64.encode64("#{user.single_access_token}:X").strip}"
  end

  def generate_cookie(user)
    "user_credentials=#{user.persistence_token}::#{user.id};"
  end

  def parsed_response
    JSON.parse(response.body)
  end

  before_all do
    @account = Account.find_by!(full_domain: 'localhost.freshgenie.com')
    @account.make_current
  end

  before(:each) do
    @account.make_current
    host! 'localhost.freshgenie.com'
    activate_authlogic
    allow(UserSession).to receive(:sign_cookie).and_return(false)
    allow_any_instance_of(User).to receive(:api_key_enabled?).and_return(true)
  end

  let(:agent_user) do
    @account.make_current
    create(:user_agent)
  end

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(agent_user),
      'HTTP_COOKIE' => generate_cookie(agent_user)
    }
  end

  def multipart_headers
    {
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(agent_user),
      'HTTP_COOKIE' => generate_cookie(agent_user)
    }
  end

  let(:category) do
    @account.make_current
    create_service_category
  end

  def fixture_upload(path, content_type = 'image/jpeg')
    Rack::Test::UploadedFile.new(
      Rails.root.join("spec/fixtures/files#{path}"),
      content_type
    )
  end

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

    context 'with invalid file type' do
      it 'rejects attachment with disallowed extension on create', testID: '61795510' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.pdf).to_json)
        field = item.flat_fields.first

        post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
             params: {
               email: agent_user.email,
               "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
             },
             headers: multipart_headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to include('supported')
      end
    end
  end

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

    context 'with invalid file type' do
      it 'rejects attachment with disallowed extension on update', testID: '61795512' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.pdf).to_json)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
            },
            headers: multipart_headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to include('supported')
      end
    end
  end
end
