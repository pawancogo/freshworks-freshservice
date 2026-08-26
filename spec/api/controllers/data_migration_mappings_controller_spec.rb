# frozen_string_literal: true
require 'spec_helper'
RSpec.describe DataMigrationMappingsController, type: :controller, v2_controller: true do
  include WorkspaceTestHelper
  include DataMigrationHelper
  include GroupHelper

  before_all do
    @source_workspace = create_workspace(primary: false)
    @target_workspace = create_workspace(primary: false)
    @s_group = create_group(@account, {workspace_id: @source_workspace.display_id})
    @t_group = create_group(@account, {workspace_id: @target_workspace.display_id})
  end

  before do
    setup
    stub_private_api
  end

  def wrap_cname(params)
    {data_migration_mapping: params}
  end

  context 'with valid params' do
    describe '#create' do
      it 'should creates a new data migration mapping' do
        valid_params = {
            source_workspace_id: @source_workspace.display_id,
            target_workspace_id: @target_workspace.display_id,
            group_mappings: [
                {source_group_id: @s_group.id, target_group_id: @t_group.id}
            ]
        }
        post(:create, construct_params(valid_params))
        assert_response(201)
        result = JSON.parse(@response.body).with_indifferent_access
        expect(result.dig(:data_migration_mapping, :source_workspace_id)).to eq(@source_workspace.display_id)
        expect(result.dig(:data_migration_mapping, :target_workspace_id)).to eq(@target_workspace.display_id)
        expect(result.dig(:data_migration_mapping, :group_mappings).first[:source_group_id]).to eq(@s_group.id)
        expect(result.dig(:data_migration_mapping, :group_mappings).first[:target_group_id]).to eq(@t_group.id)
      end

      it 'should creates a new data migration mapping without group_mappings' do
        valid_params = {
            source_workspace_id: @source_workspace.display_id,
            target_workspace_id: @target_workspace.display_id,
            group_mappings: []
        }
        post(:create, construct_params(valid_params))
        assert_response(201)
        result = JSON.parse(@response.body).with_indifferent_access
        expect(result.dig(:data_migration_mapping, :source_workspace_id)).to eq(@source_workspace.display_id)
        expect(result.dig(:data_migration_mapping, :target_workspace_id)).to eq(@target_workspace.display_id)
        expect(result.dig(:data_migration_mapping, :group_mappings)).to be_empty
      end
    end

    describe '#update' do
      it 'should update the group mappings hash' do
        data_mig_rec = create_data_migration_mappings({source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        update_params = {source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id, group_mappings: [{source_group_id: @s_group.id, target_group_id: @t_group.id}]}
        put(:update, construct_params({id: data_mig_rec.id}, update_params))
        assert_response(200)
        result = JSON.parse(@response.body)
        mappings = result.dig('data_migration_mapping', 'group_mappings').first
        expect(mappings['source_group_id']).to eq(@s_group.id)
        expect(mappings['target_group_id']).to eq(@t_group.id)
      end
    end

    describe '#destroy' do
      it 'should delete the given migration group mapping record' do
        data_mig_rec = create_data_migration_mappings({source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        delete(:destroy, controller_params(id: data_mig_rec.id))
        assert_response(204)
      end
    end

    describe '#show' do
      it 'should return the data migration record' do
        valid_params = {
            source_workspace_id: @source_workspace.display_id,
            target_workspace_id: @target_workspace.display_id,
            group_mappings: [
                {source_group_id: @s_group.id, target_group_id: @t_group.id}
            ]
        }
        data_mig_rec = create_data_migration_mappings(valid_params)
        get(:show, controller_params(id: data_mig_rec.id))
        assert_response(200)
        result = JSON.parse(@response.body)
        expect(result.dig('data_migration_mapping', 'source_workspace_id')).to eq(data_mig_rec.source_workspace_id)
        expect(result.dig('data_migration_mapping', 'target_workspace_id')).to eq(data_mig_rec.target_workspace_id)
        expect(result.dig('data_migration_mapping', 'group_mappings').size).to eq(data_mig_rec.group_mappings.size)
      end
    end

    describe '#index' do
      it 'should return list of data migration records' do
        create_data_migration_mappings({
                                           source_workspace_id: @source_workspace.display_id,
                                           target_workspace_id: @target_workspace.display_id,
                                           group_mappings: [
                                               {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                           ]
                                       })
        create_data_migration_mappings({
                                           source_workspace_id: @target_workspace.display_id,
                                           target_workspace_id: @source_workspace.display_id,
                                           group_mappings: [
                                               {source_group_id: @t_group.id, target_group_id: @s_group.id}
                                           ]
                                       })
        get(:index, controller_params)
        assert_response(200)
        result = JSON.parse(@response.body)
        result['data_migration_mappings']&.each { |mapping| expect(mapping.key?('group_mappings')).to(eq(true)) }
      end

      it 'assigns items based on group_id as empty' do
        group_id = [@s_group.id, @t_group.id].max + 1_000_000
        create_data_migration_mappings({
                                         source_workspace_id: @source_workspace.display_id,
                                         target_workspace_id: @target_workspace.display_id,
                                         group_mappings: [
                                           {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                         ]
                                       })
        create_data_migration_mappings({
                                         source_workspace_id: @target_workspace.display_id,
                                         target_workspace_id: @source_workspace.display_id,
                                         group_mappings: [
                                           {source_group_id: @t_group.id, target_group_id: @s_group.id}
                                         ]
                                       })
        get(:index, controller_params(agent_group_id: group_id))
        assert_response(200)
        result = JSON.parse(@response.body)
        expect(result['data_migration_mappings']).to be_empty
      end
      it 'assigns items based on group_id as value' do
        group_id = @s_group.id
        create_data_migration_mappings({
                                         source_workspace_id: @source_workspace.display_id,
                                         target_workspace_id: @target_workspace.display_id,
                                           group_mappings: [
                                           {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                         ]
                                       })
        create_data_migration_mappings({
                                         source_workspace_id: @target_workspace.display_id,
                                         target_workspace_id: @source_workspace.display_id,
                                         group_mappings: [
                                           {source_group_id: @t_group.id, target_group_id: @s_group.id}
                                         ]
                                       })
        get(:index, controller_params(agent_group_id: group_id))
        assert_response(200)
        mapping = double('Mapping', group_mappings: [{ 'source_group_id' => @s_group.id, 'target_group_id' => @t_group.id }])
        result = JSON.parse(@response.body)
        expect(result['data_migration_mappings'][0]['group_mappings']).to eq(mapping.group_mappings)
      end
      it 'assigns items based on workspace as value' do
        workspace_id = @target_workspace.display_id
        create_data_migration_mappings({
                                         source_workspace_id: @source_workspace.display_id,
                                         target_workspace_id: @target_workspace.display_id,
                                         group_mappings: [
                                           {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                         ]
                                       })
        create_data_migration_mappings({
                                         source_workspace_id: @target_workspace.display_id,
                                         target_workspace_id: @source_workspace.display_id,
                                         group_mappings: [
                                           {source_group_id: @t_group.id, target_group_id: @s_group.id}
                                         ]
                                       })
        get(:index, controller_params(workspace_id: workspace_id))
        assert_response(200)
        mapping = double('Mapping', target_workspace_id: @target_workspace.display_id)
        result = JSON.parse(@response.body)
        expect(result['data_migration_mappings'][0]['target_workspace_id']).to eq(mapping.target_workspace_id)
      end
      it 'assigns items based on workspace as null' do
        workspace_id = [@source_workspace.display_id, @target_workspace.display_id].max + 1_000_000
        create_data_migration_mappings({
                                         source_workspace_id: @source_workspace.display_id,
                                         target_workspace_id: @target_workspace.display_id,
                                         group_mappings: [
                                           {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                         ]
                                       })
        create_data_migration_mappings({
                                         source_workspace_id: @target_workspace.display_id,
                                         target_workspace_id: @source_workspace.display_id,
                                         group_mappings: [
                                           {source_group_id: @t_group.id, target_group_id: @s_group.id}
                                         ]
                                       })
        get(:index, controller_params(workspace_id: workspace_id))
        assert_response(200)
        result = JSON.parse(@response.body)
        expect(result['data_migration_mappings']).to be_empty
      end
      it 'assigns items based on workspace as value and agent group id as value' do
        workspace_id = @target_workspace.display_id
        group_id = @s_group.id
        create_data_migration_mappings({
                                         source_workspace_id: @source_workspace.display_id,
                                         target_workspace_id: @target_workspace.display_id,
                                         group_mappings: [
                                           {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                         ]
                                       })
        create_data_migration_mappings({
                                         source_workspace_id: @target_workspace.display_id,
                                         target_workspace_id: @source_workspace.display_id,
                                         group_mappings: [
                                           {source_group_id: @t_group.id, target_group_id: @s_group.id}
                                         ]
                                       })
        get(:index, controller_params(workspace_id: workspace_id, agent_group_id: group_id))
        assert_response(200)
        result = JSON.parse(@response.body)
        expect(result['data_migration_mappings']).not_to be_empty
      end

    end
  end

  context 'with invalid params' do
    describe '#create' do
      it 'should return 400' do
        invalid_params = {source_workspace_id: Faker::Number.number(digits: 3).to_i, target_workspace_id: Faker::Number.number(digits: 3).to_i}
        post(:create, construct_params(invalid_params))
        assert_response(400)
      end

      it 'should return error' do
        allow_any_instance_of(DataMigrationMapping).to receive(:valid?).and_return(false)
        valid_params = {
            source_workspace_id: @source_workspace.display_id,
            target_workspace_id: @target_workspace.display_id,
            group_mappings: [
                {source_group_id: @s_group.id, target_group_id: @t_group.id}
            ]
        }
        post(:create, construct_params(valid_params))
        assert_response(500)
      end

      it 'should return error if group_id is blank' do
        post(:create, construct_params({
                                           source_workspace_id: @source_workspace.display_id,
                                           target_workspace_id: @target_workspace.display_id,
                                           group_mappings: [
                                               {source_group_id: nil, target_group_id: nil}
                                           ]
                                       }))
        assert_response(400)
        result = JSON.parse(@response.body)
        expect(result['errors'][0]['field']).to eq('group_mappings')
        expect(result['errors'][0]['code']).to eq('invalid_value')
      end

      it 'should return error if source_workspace_id and target_workspace_id are same' do
        post(:create, construct_params({
                                           source_workspace_id: @source_workspace.display_id,
                                           target_workspace_id: @source_workspace.display_id,
                                           group_mappings: [
                                               {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                           ]
                                       }))
        assert_response(400)
        result = JSON.parse(@response.body)
        expect(result['errors'][0]['field']).to eq('workspace_id')
        expect(result['errors'][0]['code']).to eq('invalid_value')
      end

      it 'should return error if workspace_id is not valid one' do
        post(:create, construct_params({
                                           source_workspace_id: Faker::Number.number(digits: 3).to_i,
                                           target_workspace_id: @source_workspace.display_id,
                                           group_mappings: [
                                               {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                           ]
                                       }))
        assert_response(400)
        result = JSON.parse(@response.body)
        expect(result['errors'][0]['field']).to eq('workspace')
        expect(result['errors'][0]['code']).to eq('invalid_value')
      end

      it 'should return error if group_id is blank' do
        post(:create, construct_params({
                                           source_workspace_id: @source_workspace.display_id,
                                           target_workspace_id: @target_workspace.display_id,
                                           group_mappings: [
                                               {source_group_id: Faker::Number.number(digits: 10).to_i, target_group_id: Faker::Number.number(digits: 10).to_i}
                                           ]
                                       }))
        assert_response(400)
        result = JSON.parse(@response.body)
        expect(result['errors'][0]['field']).to eq('groups')
        expect(result['errors'][0]['code']).to eq('invalid_value')
      end
    end

    describe '#show' do
      it 'should return 404' do
        get(:show, controller_params(id: @account.data_migration_mappings.last&.id.to_i + Faker::Number.number(digits: 2).to_i))
        assert_response(404)
      end
    end

    describe '#update' do
      it 'should return 400' do
        data_mig_rec = create_data_migration_mappings({source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        invalid_params = {group_mapping: [{source_group: 2, target_group: 3}]}
        put(:update, construct_params({id: data_mig_rec.id}, invalid_params))
        assert_response(400)
        result = JSON.parse(@response.body)
        expect(result.dig('description')).to eq('Validation failed')
      end

      it 'should return error as ws mapping can not be updated' do
        data_mig_rec = create_data_migration_mappings({source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        update_params = {source_workspace_id: @target_workspace.display_id, target_workspace_id: @source_workspace.display_id, group_mappings: [{source_group_id: @s_group.id, target_group_id: @t_group.id}]}
        put(:update, params: {id: data_mig_rec.id, **update_params})
        assert_response(400)
        result = JSON.parse(@response.body)
        expect(result.dig('errors', 0, 'message')).to eq('source_workspace_id and target_workspace_id cannot be updated once created')
      end

      it 'should return error' do
        data_mig_rec = create_data_migration_mappings({source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        allow_any_instance_of(DataMigrationMapping).to receive(:valid?).and_return(false)
        update_params = {source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id, group_mappings: [{source_group_id: @s_group.id, target_group_id: @t_group.id}]}
        put(:update, construct_params({id: data_mig_rec.id}, update_params))
        assert_response(500)
      end
    end
  end
end
