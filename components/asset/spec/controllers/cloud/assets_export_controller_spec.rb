# frozen_string_literal: true
require_relative('../../spec_helper')

module Cloud
  RSpec.describe AssetsExportController, v2_controller: true do
    routes { Asset::Engine.routes }
    include(ResponseFormatHelper)
    include(Asset::AssetsTestHelper)
    include(JsonPattern)
    include(Itil::ItilModuleHelper)

    CLOUD_SIDELOADS = %w(ci_type_name location_name used_by department_name agent_name group_name)

    before do
      allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(true)
      @account = Account.current
      @module_type = 'ci'
      initial_setup
      common_setup
    end

    def common_setup
      Cmdb::ConfigItem.all.each { |asset| asset.destroy }
    end

    let(:cloud_ci_type) { @account.ci_types.cloud }

    describe '#export' do

      it 'should show access denied error when account does not have cmdb feature' do
        allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(false)

        post :create, controller_params({version: 'private', format: :json, assets_export: {format: 'csv', ci_type_id: cloud_ci_type.id, fields: [{name: 'name'}]}}, false)

        assert_response 403
      end

      it 'should show validation error when format is invalid' do
        prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
        params = {
          format:'pdf',
          ci_type_id: cloud_ci_type.id,
          export_mode: 'asset_type',
          include_subtypes: true,
          filter_view_metadata: {view_id: 'all', view_name: 'All Cloud Assets', is_additional_filter_applied: false}.to_json,
          fields: [{name: 'name'}, {name: 'ci_type_id'}, {name: 'description'}, {name: 'impact'}, {name: 'user_id'}, {name: 'department_id'}, {name: 'agent_id'}, {name: 'assigned_on'}, {name: 'location_id'}]
        }

        post :create, controller_params({version: 'private', format: :json, assets_export: params}, false)

        assert_response 400
        expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('format', :not_included, list: CloudConstants::EXPORT_FORMATS.join(','))])
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count)
      end

      it 'should show validation error when ci_type_id is not cloud or its subtype' do
        prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
        hardware_ci_type_id = @account.ci_types.hardware.id
        params = {
          format:'csv',
          ci_type_id: hardware_ci_type_id,
          export_mode: 'asset_type',
          include_subtypes: true,
          filter_view_metadata: {view_id: 'all', view_name: 'All Cloud Assets', is_additional_filter_applied: false}.to_json,
          fields: [{name: 'name'}, {name: 'ci_type_id'}, {name: 'description'}, {name: 'impact'}, {name: 'user_id'}, {name: 'department_id'}, {name: 'agent_id'}, {name: 'assigned_on'}, {name: 'location_id'}]
        }

        post :create, controller_params({version: 'private', format: :json, assets_export: params}, false)

        assert_response 400
        expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('ci_type_id', :invalid_cloud_asset_type, {id: hardware_ci_type_id})])
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count)
      end

      it 'should show validation error when default field name is invalid' do
        prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
        params = {
          format:'csv',
          ci_type_id: @account.ci_types.cloud.id,
          export_mode: 'asset_type',
          include_subtypes: true,
          filter_view_metadata: {view_id: 'all', view_name: 'All Cloud Assets', is_additional_filter_applied: false}.to_json,
          fields: [{name: 'name'}, {name: 'ci_type_id'}, {name: 'description_wrong'}, {name: 'impact'}, {name: 'user_id'}, {name: 'department_id'}, {name: 'agent_id'}, {name: 'assigned_on'}, {name: 'location_id'}]
        }

        post :create, controller_params({version: 'private', format: :json, assets_export: params}, false)

        assert_response 400
        expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('fields[2]', 'field: invalid_default_field')])
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count)
      end

      it 'should not enqueue csv export job when export limit is reached' do
        prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
        params = {
          format:'csv',
          ci_type_id: @account.ci_types.cloud.id,
          export_mode: 'asset_type',
          include_subtypes: true,
          filter_view_metadata: {view_id: 'all', view_name: 'All Cloud Assets', is_additional_filter_applied: false}.to_json,
          fields: [{name: 'name'}, {name: 'ci_type_id'}]
        }
        allow_any_instance_of(Cloud::AssetsExportController).to receive(:limit_exceeded?).and_return(true)

        post :create, controller_params({version: 'private', format: :json, assets_export: params}, false)

        assert_response 200
        expect(parsed_response['message']).to eql(I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('export_data.ci_export.reached_limit')))
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count)
      end

      it 'should enqueue csv export job' do
        prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
        params = {
          format:'csv',
          ci_type_id: cloud_ci_type.id,
          export_mode: 'asset_type',
          include_subtypes: true,
          filter_view_metadata: {view_id: 'all', view_name: 'All Cloud Assets', is_additional_filter_applied: false}.to_json,
          fields: [{name: 'name'}, {name: 'ci_type_id'}, {name: 'description'}, {name: 'impact'}, {name: 'user_id'}, {name: 'department_id'}, {name: 'agent_id'}, {name: 'assigned_on'}, {name: 'location_id'}]
        }

        post :create, controller_params({version: 'private', format: :json, assets_export: params}, false)

        assert_response 200
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count + 1)
      end

      it 'should enqueue xlsx export job' do
        prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
        params = {
          format:'xlsx',
          ci_type_id: cloud_ci_type.id,
          export_mode: 'asset_type',
          include_subtypes: true,
          filter_view_metadata: {view_id: 'all', view_name: 'All Cloud Assets', is_additional_filter_applied: false}.to_json,
          fields: [{name: 'name'}, {name: 'ci_type_id'}, {name: 'description'}, {name: 'impact'}, {name: 'user_id'}, {name: 'department_id'}, {name: 'agent_id'}, {name: 'assigned_on'}, {name: 'location_id'}]
        }

        post :create, controller_params({version: 'private', format: :json, assets_export: params}, false)

        assert_response 200
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count + 1)
      end

      it 'should enqueue csv export job with no ci type id' do
        prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
        params = {
          format:'csv',
          export_mode: 'current_view',
          filter_view_metadata: {view_id: 'all', view_name: 'All Cloud Assets', is_additional_filter_applied: false}.to_json,
          fields: [{name: 'name'}, {name: 'ci_type_id'}, {name: 'description'}, {name: 'impact'}, {name: 'user_id'}, {name: 'department_id'}, {name: 'agent_id'}, {name: 'assigned_on'}, {name: 'location_id'}]
        }

        post :create, controller_params({version: 'private', format: :json, assets_export: params}, false)

        assert_response 200
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count + 1)
      end

      it 'should enqueue csv export job with filters' do
        prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
        params = {
          format:'csv',
          export_mode: 'current_view',
          fields: [{name: 'name'}, {name: 'ci_type_id'}, {name: 'description'}, {name: 'impact'}, {name: 'user_id'}, {name: 'department_id'}, {name: 'agent_id'}, {name: 'assigned_on'}, {name: 'location_id'}],
          filter_view_metadata: {view_id: 'all', view_name: 'All Cloud Assets', is_additional_filter_applied: true}.to_json,
          filters: [{ condition: 'department_id', operator: 'is_in', ff_name: 'default', value: ['1']}]
        }

        post :create, controller_params({version: 'private', format: :json, assets_export: params}, false)

        assert_response 200
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count + 1)
      end

      it 'should complete the export after enqueued' do
        DataExport.destroy_all
        params = {
          format:'csv',
          ci_type_id: cloud_ci_type.id,
          export_mode: 'asset_type',
          include_subtypes: true,
          filter_view_metadata: {view_id: 'all', view_name: 'All Cloud Assets', is_additional_filter_applied: false}.to_json,
          fields: [{name: 'name'}, {name: 'ci_type_id'}, {name: 'description'}, {name: 'impact'}, {name: 'user_id'}, {name: 'department_id'}, {name: 'agent_id'}, {name: 'assigned_on'}, {name: 'location_id'}]
        }
        create_config_item({ci_type_id: cloud_ci_type.id, name: 'cloud_asset' })
        Sidekiq::Testing.inline! do
          post :create, controller_params({version: 'private', format: :json, assets_export: params}, false)
        end
        expect(DataExport.of_type(:ci).last.status).to be(DataExport::EXPORT_STATUS[:completed])
      end

      it 'should not enqueue csv export job when user has insufficient workspace privilege' do
        allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(false)
        params = {
          format:'csv',
          export_mode: 'current_view',
          fields: [{name: 'name'}, {name: 'ci_type_id'}, {name: 'description'}, {name: 'impact'}, {name: 'user_id'}, {name: 'department_id'}, {name: 'agent_id'}, {name: 'assigned_on'}, {name: 'location_id'}],
          filter_view_metadata: {view_id: 'all', view_name: 'All Cloud Assets', is_additional_filter_applied: true}.to_json,
          filters: [{ condition: 'workspace_id', operator: 'is', ff_name: 'default', value: '1'}]
        }
        post :create, controller_params({version: 'private', format: :json, assets_export: params}, false)
        assert_response 403
      end

      it 'should enqueue csv export job with workspace filters' do
        params = {
          format:'csv',
          export_mode: 'current_view',
          filter_view_metadata: {view_id: 'all', view_name: 'All Cloud Assets', is_additional_filter_applied: true}.to_json,
          fields: [{name: 'name'}, {name: 'ci_type_id'}, {name: 'description'}, {name: 'impact'}, {name: 'user_id'}, {name: 'department_id'}, {name: 'agent_id'}, {name: 'assigned_on'}, {name: 'location_id'}],
          filters: [{ condition: 'workspace_id', operator: 'is', ff_name: 'default', value: '1'}]
        }

        Sidekiq::Testing.inline! do
          post :create, controller_params({version: 'private', format: :json, assets_export: params}, false)
        end

        assert_response 200
      end

      it 'should export cloud assets and push export event to central', focus: true do
        params = {
          format:'csv',
          export_mode: 'current_view',
          filter_view_metadata: {view_id: 'all', view_name: 'All Cloud Assets', is_additional_filter_applied: true}.to_json,
          fields: [{name: 'name'}, {name: 'ci_type_id'}, {name: 'description'}, {name: 'impact'}, {name: 'user_id'}, {name: 'department_id'}, {name: 'agent_id'}, {name: 'assigned_on'}, {name: 'location_id'}],
          filters: [{ condition: 'workspace_id', operator: 'is', ff_name: 'default', value: '1'}]
        }
        expect_any_instance_of(DataExport).to receive(:push_to_central_v2)

        Sidekiq::Testing.inline! do
          post :create, controller_params({version: 'private', format: :json, assets_export: params}, false)
        end
      end
    end

    after do
      teardown
      Cmdb::ConfigItem.all.each { |asset| asset.destroy }
    end
  end
end
