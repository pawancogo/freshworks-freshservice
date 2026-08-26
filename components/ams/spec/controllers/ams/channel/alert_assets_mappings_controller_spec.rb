# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe Ams::Channel::AlertAssetMappingsController, type: :controller, v2_controller: true do
  routes { Ams::Engine.routes }
  include Ams::ChannelAuthHelper
  include Cmdb::CmdbTestHelper
  include Ams::ConfigsHelper
  setup :activate_authlogic

  before_all do
    @account.features.service_awareness.create
    create_alert_config
  end

  before do
    setup
  end

  def create_alert_config
    ams_workspace = Workspace.primary_workspace.make_current
    Config.clear_cache_for(:alert_management)
    return Config.alert_management(Workspace.current) if Config.alert_management(Workspace.current)
    Config.alert_management = {
      ams_account_id: rand(1..10),
      secret: SecureRandom.hex(140),
      url: SecureRandom.hex(140),
      workspace: ams_workspace,
    }
    Config.alert_management(ams_workspace)
  end

  describe 'Authentication' do
    let(:parameters) do
      {
        alerts_assets_map: [{
          alert_id: Faker::Number.number(digits: 5).to_i,
          root_asset_display_id:Faker::Number.number(digits: 5).to_i,
          root_asset_display_name: Faker::Name.name,
          level: rand(1..5)
        }]
      }
    end

    context 'valid auth and parameters' do
      it 'responds accepted' do
        allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
        request.headers['Authorization'] = "#{auth_token}"
        post :associate_impacted_services , params: parameters, format: :json
        expect(response.status).to eq(202)
      end

      shared_examples 'invalid_header' do |header|
        it "with header '#{header}' responds Unauthorized" do
          request.headers['Authorization'] = header
          post :associate_impacted_services, params: parameters, format: :json
          expect(response.status).to eq(401)
        end
      end
    end
  end

  describe 'bad request scenarios' do
    it 'no asset information is supplied' do
      allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
      request.headers['Authorization'] = "#{auth_token}"

      post :associate_impacted_services, params: { alerts_assets_map: [] }, format: :json
      expect(response.status).to eq(400)
    end

    it 'more asset information is supplied' do
      allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
      request.headers['Authorization'] = "#{auth_token}"
      params = { alerts_assets_map: [] }

      6.times do
        params[:alerts_assets_map] << {
          alert_id: Faker::Number.number(digits: 3),
          root_asset_display_id:Faker::Number.number(digits: 4),
          root_asset_display_name: Faker::Name.name,
          level: rand(1..5)
        }
      end
      post :associate_impacted_services, params: params, format: :json
      expect(response.status).to eq(400)
    end

    it 'alert id is not supplied' do
      allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
      request.headers['Authorization'] = "#{auth_token}"
      params = { alerts_assets_map: [] }

      3.times do
        params[:alerts_assets_map] << {
          alert_id: nil,
          root_asset_display_id: Faker::Number.number(digits: 5).to_i,
          root_asset_display_name: Faker::Name.name,
          level: rand(1..5)
        }
      end
      post :associate_impacted_services, params: params, format: :json
      expect(response.status).to eq(400)
    end

    it 'level is not with in bounds' do
      allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
      request.headers['Authorization'] = "#{auth_token}"
      params = { alerts_assets_map: [] }

      3.times do
        params[:alerts_assets_map] << {
          alert_id: Faker::Number.number(digits: 3).to_i,
          root_asset_display_id: Faker::Number.number(digits: 4).to_i,
          root_asset_display_name: Faker::Name.name,
          level: 7
        }
      end
      post :associate_impacted_services, params: params, format: :json
      expect(response.status).to eq(400)
    end

    it 'neither of the required params are sent' do
      allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
      request.headers['Authorization'] = "#{auth_token}"
      params = { alerts_assets_map: [] }

      3.times do
        params[:alerts_assets_map] << {
          alert_id: Faker::Number.number(digits: 3).to_i,
          root_asset_display_id: nil,
          root_asset_display_name: nil,
          level: 7
        }
      end
      post :associate_impacted_services, params: params, format: :json
      expect(response.status).to eq(400)
    end
  end

  describe 'enqueue worker' do

    it 'enqueue worker' do
      allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
      params = ActionController::Parameters.new({
        alerts_assets_map: [{
          alert_id: Faker::Number.number(digits: 5).to_i,
          root_asset_display_id:Faker::Number.number(digits: 5).to_i,
          root_asset_display_name: Faker::Name.name,
          level: rand(1..5)
        }]
      })
      request.headers['Authorization'] = "#{auth_token}"
      expect(SidekiqWorker).to receive(:enqueue).with(Ams::AlertAssetAssociationWorker, hash_including({
        account_id: @acc.id,
        alerts_assets_map: params[:alerts_assets_map]
      }))

      post :associate_impacted_services , params: params, format: :json
      expect(response.status).to eq(202)
    end
  end

  describe 'responds 403' do
    it 'when service awarness feature not present' do
      params = {
        alerts_assets_map: [{
          alert_id: Faker::Number.number(digits: 5).to_i,
          root_asset_display_id:Faker::Number.number(digits: 5).to_i,
          root_asset_display_name: Faker::Name.name,
          level: rand(1..5)
        }]
      }
      @account.features.service_awareness.destroy!
      request.headers['Authorization'] = "#{auth_token}"

      post :associate_impacted_services , params: params, format: :json
      expect(response.status).to eq(403)
    end
  end
end
