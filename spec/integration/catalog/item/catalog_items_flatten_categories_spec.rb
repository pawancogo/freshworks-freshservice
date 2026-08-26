# frozen_string_literal: true

require_relative '../../../integration_spec_helper'

RSpec.describe 'Support Portal V2 Service Catalog flatten_categories', type: :request do
  include ::Catalog::ItemHelper

  let(:account) { Account.current }
  let(:requester) { add_new_user(account) }

  let(:headers) do
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'HTTP_HOST' => 'localhost.freshgenie.com',
      'HTTP_COOKIE' => generate_cookie(requester)
    }
  end

  let!(:parent_category) do
    parent = create_service_category
    parent.visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
    parent.save!
    parent
  end

  let!(:child_category) do
    create_child_service_category(
      parent_id: parent_category.id,
      visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
    ).tap(&:reload)
  end

  before_all do
    @account = make_account_current
    @account.enable_support_v2 unless @account.support_v2?
  end

  before do
    @account = account
    @account.make_current
    @account.enable_itsm_category_hierarchy! unless @account.itsm_category_hierarchy?
    ensure_domain_mapping!
  end

  after do
    @account.clear_itsm_category_hierarchy! if @account.itsm_category_hierarchy?
  end

  describe 'GET /support/v2/catalog/items' do
    it 'returns all category levels with depth and sub-category hierarchy info when flatten_categories=true' do
      get '/support/v2/catalog/items', params: { flatten_categories: 'true' }, headers: headers

      expect(response).to have_http_status(:ok)
      categories = parsed_response['categories']
      parent_json = categories.find { |category| category['id'] == parent_category.id }
      child_json = categories.find { |category| category['id'] == child_category.id }

      expect(child_json).to be_present
      expect(child_json['depth']).to eq(1)
      expect(parent_json['depth']).to eq(0)
      expect(parent_json['hierarchy_info']['has_sub_category']).to be(true)
    end

    it 'returns only root-level categories when flatten_categories is not set' do
      get '/support/v2/catalog/items', headers: headers

      expect(response).to have_http_status(:ok)
      category_ids = parsed_response['categories'].map { |category| category['id'] }
      expect(category_ids).to include(parent_category.id)
      expect(category_ids).not_to include(child_category.id)
    end
  end

  private

  def ensure_domain_mapping!
    return if DomainMapping.exists?(domain: 'localhost.freshgenie.com')

    DomainMapping.find_or_create_by!(domain: 'localhost.freshgenie.com') do |dm|
      dm.account_id = @account.id
      dm.portal_id = @account.main_portal_from_cache&.id
    end
  end
end
