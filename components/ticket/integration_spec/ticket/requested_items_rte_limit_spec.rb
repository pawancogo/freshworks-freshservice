# frozen_string_literal: true

require Rails.root.join('spec/support/itil/catalog_item_helper.rb')

RSpec.describe 'Public API - RTE content size limit', type: :request do
  include ::Catalog::ItemHelper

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
    original_connection = ActiveRecord::Base.connection
    allow(ActiveRecord::Base).to receive(:connection).and_return(original_connection)
    allow(ActiveRecord::Base.connection_pool).to receive(:connection).and_return(original_connection)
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

  def json_headers
    headers
  end

  let(:category) do
    @account.make_current
    create_service_category
  end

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

  context 'with HTML content size limit during creation' do
    it 'accepts RTE content within 1 MB size limit during creation', testID: %w[61774231 61774261] do
      item = create_service_item_with_rte_field(category.id)
      rte_field = item.flat_fields.first
      content_within_limit = '<p>' + ('x' * (512 * 1024)) + '</p>'

      post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
           params: {
             email: agent_user.email,
             custom_fields: {
               "#{rte_field.api_name}": content_within_limit
             }
           }.to_json,
           headers: json_headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['service_request']['id']).to be_present
    end

    it 'rejects RTE content exceeding 1 MB size limit during creation' do
      item = create_service_item_with_rte_field(category.id)
      rte_field = item.flat_fields.first
      content_exceeding_limit = '<p>' + ('x' * (1024 * 1024)) + '</p>'

      post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
           params: {
             email: agent_user.email,
             custom_fields: {
               "#{rte_field.api_name}": content_exceeding_limit
             }
           }.to_json,
           headers: json_headers

      expect(response).to have_http_status(:bad_request)
    end
  end

  context 'with HTML content size limit during update' do
    it 'accepts RTE content within 1 MB size limit during update', testID: %w[61774261 61774231] do
      item = create_service_item_with_rte_field(category.id)
      rte_field = item.flat_fields.first
      service_request = create_service_request(requester_id: agent_user.id)
      requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
      content_within_limit = '<p>' + ('x' * (512 * 1024)) + '</p>'

      put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
          params: {
            custom_fields: {
              "#{rte_field.api_name}": content_within_limit
            }
          }.to_json,
          headers: json_headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['requested_item']['id']).to be_present
    end

    it 'rejects RTE content exceeding 1 MB size limit during update' do
      item = create_service_item_with_rte_field(category.id)
      rte_field = item.flat_fields.first
      service_request = create_service_request(requester_id: agent_user.id)
      requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
      content_exceeding_limit = '<p>' + ('x' * (1024 * 1024)) + '</p>'

      put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
          params: {
            custom_fields: {
              "#{rte_field.api_name}": content_exceeding_limit
            }
          }.to_json,
          headers: json_headers

      expect(response).to have_http_status(:bad_request)
    end
  end
end
