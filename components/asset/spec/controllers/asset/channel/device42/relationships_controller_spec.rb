# frozen_string_literal: true
require_relative('../../../../spec_helper')

RSpec.describe Asset::Channel::Device42::RelationshipsController, type: :controller, v2_controller: true do
  routes { Asset::Engine.routes }

  include Asset::RelationshipsTestHelper
  include JsonPattern
  include AsyncApiJobsHelper

  before_all do
    secret = Psych.load_file(
      Rails.root.join('config/service_configs.yml')
    )[Rails.env]['service_configs']['device_42']

    body = {
      'iss': 'device_42',
      'iat': (Time.now.utc.to_f * 1000).to_i,
      'exp': ((Time.now.utc + 7.days).to_f * 1000).to_i,
      'aud': 'Freshservice'
    }

    @token = JWT.encode(body, secret)
    @relationship_types = @account.relationship_types.map(&:id)
    @windows_server_type = @account.ci_types.find_by(label: 'Windows Server')
    @asset_ids = []
    Asset::RelationshipsTestHelper::WIN_ASSETS_PER_ACCOUNT.times do
      (@asset_ids << @account.config_items.create(name: Faker::Name.name, ci_type_id: @windows_server_type.id, roots_ref_id: @windows_server_type.ref_id).id)
    end
  end

  before(:each) do
    setup
    request.headers['Authorization'] = "Token #{@token}"
  end

  it('node relationships for an asset') do
    parent = @account.config_items.where(ci_type_id: @windows_server_type.id).first
    children = @account.config_items.where(ci_type_id: @windows_server_type.id)
    sample_relationship_type = @account.relationship_types.first
    rels = []
    Asset::RelationshipsTestHelper::WIN_ASSETS_PER_ACCOUNT.times do |i|
      (rels << create_relationship(parent, children[i], sample_relationship_type))
    end
    relationship_array = @account.ci_relationships.where('(primary_type = ? and primary_id = ?) or (secondary_type = ? and secondary_id = ?)', 'Cmdb::ConfigItem', parent.id, 'Cmdb::ConfigItem', parent.id).includes(:primary, :secondary).order('id desc')
    get(:node_relationships, controller_params(module_name: 'assets', id: parent.display_id))
    assert_response(200)
    match_json(relationship_index_pattern(relationship_array))
  end

  it('node relationships for an invalid asset') do
    get(:node_relationships, controller_params(module_name: 'assets', id: @account.config_items.map(&:display_id).max + 1))
    assert_response(404)
  end

  it('bulk create with success') do
    request_id = SecureRandom.uuid
    allow_any_instance_of(ActionController::TestRequest).to(receive(:uuid).and_return(request_id))
    allow(CloudAdapter::Storage).to receive(:store)
    single_create_param = public_create_api_payload(@asset_ids[0], 'asset', @asset_ids[0], 'asset', @relationship_types[0])
    post(:bulk_create, construct_params(relationships: ([single_create_param])))
    job_details = job_details_from_redis(Account.current.id, request_id)
    expect(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['QUEUED'].to_s).to(eq(job_details['status_id']))
    assert_response(202)
    actual_response = parse_response(response.body)
    expect(actual_response['job_id']).to(eq(request_id))
    expect(actual_response['href']).to(match("/api/channel/device42/jobs/#{request_id}"))
    ensure
  end

  it('bulk destroy should be success') do
    @account.ci_relationships.unscoped.where(account_id: @account.id).destroy_all
    primary_asset = create_config_item({ci_type_id: Cmdb::CiType.services.id})
    secondary_asset = create_config_item({ci_type_id: Cmdb::CiType.services.id})
    relationship_id = create_relationship(primary_asset, secondary_asset, @account.relationship_types.first).id
    Sidekiq::Testing.inline! do
      delete(:bulk_destroy, controller_params(ids: relationship_id))
    end
    assert_response(204)
    expect(Cmdb::CiRelationship.unscoped.where(account_id: @account.id)).to(be_empty)
  end
  describe 'GET index' do
    let!(:device42_relationship_fixture) do
      @account.ci_relationships.unscoped.where(account_id: @account.id).destroy_all
      parent = @account.config_items.where(ci_type_id: @windows_server_type.id).first
      children = @account.config_items.where(ci_type_id: @windows_server_type.id)
      relationship_type = @account.relationship_types.first
      Asset::RelationshipsTestHelper::WIN_ASSETS_PER_ACCOUNT.times do |i|
        create_relationship(parent, children[i], relationship_type)
      end
      { index_relation: @account.ci_relationships.includes(:primary, :secondary).order(id: :desc) }
    end

    before { allow(controller).to receive(:current_account).and_return(@account) }

    it 'returns 200 and the relationships collection (index uses FORCE INDEX scope)' do
      scoped = @account.ci_relationships
      allow(controller).to receive(:scoper).and_return(scoped)
      expect(scoped).to receive(:use_index).with(
        Asset::RelationshipConstants::CI_RELATIONSHIPS_INDEX_ACCOUNT_DELETED_ID
      ).and_return(scoped)

      get(:index, controller_params({}))

      assert_response(200)
      match_json(relationship_index_pattern(device42_relationship_fixture[:index_relation]))
    end
  end

  describe '#per_page' do
    context 'when action is index' do
      before do
        allow(controller).to receive(:action_name).and_return('index')
      end

      it 'should return 1000 when per_page is not provided' do
        controller.params = ActionController::Parameters.new({})
        expect(controller.send(:per_page)).to eq(Asset::RelationshipConstants::MAX_RELATIONSHIPS_PER_PAGE)
      end

      it 'should return the provided value when per_page is less than 1000' do
        controller.params = ActionController::Parameters.new({ per_page: 50 })
        expect(controller.send(:per_page)).to eq(50)
      end

      it 'should return 1000 when per_page is exactly 1000' do
        controller.params = ActionController::Parameters.new({ per_page: 1000 })
        expect(controller.send(:per_page)).to eq(Asset::RelationshipConstants::MAX_RELATIONSHIPS_PER_PAGE)
      end

      it 'should return 400 error when per_page is greater than 1000' do
        get(:index, controller_params(per_page: 2000))
        assert_response(400)
        actual_response = parse_response(response.body)
        expect(actual_response['description']).to eq('Validation failed')
        per_page_error = actual_response['errors'].first
        expect(per_page_error['field']).to eq('per_page')
        expect(per_page_error['message']).to eq('It should be a Positive Integer less than or equal to 1000')
        expect(per_page_error['code']).to eq('invalid_value')
      end

      it 'should handle string per_page and convert to integer' do
        controller.params = ActionController::Parameters.new({ per_page: '100' })
        expect(controller.send(:per_page)).to eq(100)
      end
    end

    context 'when action is not index' do
      before do
        allow(controller).to receive(:action_name).and_return('node_relationships')
      end

      it 'should call super and use parent per_page behavior when per_page is provided' do
        controller.params = ActionController::Parameters.new({ per_page: 20 })
        expect(controller.send(:per_page)).to eq(20)
      end

      it 'should use parent default when per_page is not provided' do
        controller.params = ActionController::Parameters.new({})
        expect(controller.send(:per_page)).to eq(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page])
      end
    end
  end
end
