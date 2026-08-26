# frozen_string_literal: true
require 'spec_helper'

RSpec.describe LookupDataHelperMethods do
  include Itil::RequesterGroupHelper
  include WorkspaceTestHelper

  let(:dummy_class) { Class.new { extend LookupDataHelperMethods } }

  describe '#ITSMLookupDataHelperMethods', account_mode: :itsm do
    before(:each) do
      # requester creation
      @itsm_requester1 = add_new_user(@account)
      @itsm_requester2 = add_new_user(@account)

      # agent creation
      @itsm_agent1 = add_agent(@account)
      @itsm_agent2 = add_agent(@account)

      # location creation
      @itsm_location1 = @account.cmdb_locations.create(name: Faker::Name.name)
      @itsm_location2 = @account.cmdb_locations.create(name: Faker::Name.name)

      # department creation
      @itsm_department1 = @account.departments.create(name: Faker::Name.name)
      @itsm_department2 = @account.departments.create(name: Faker::Name.name)

      # requester group creation
      @itsm_requester_group1 = create_requester_group(@account)
      @itsm_requester_group2 = create_requester_group(@account)
    end

    describe '#entity_metadata_for_records' do
      it 'should verify the entity metadata for list of records' do
        result = dummy_class.entity_metadata_for_records([@itsm_agent1])
        verify_entity_metadata(result, @itsm_agent1, [:id, :email, :phone, :helpdesk_agent, :name])
      end
    end

    describe '#entity_metadata_for_record_ids' do
      context '#requesters' do
        it '#should verify entity metadata for requester ids without include workspace data' do
          result = dummy_class.entity_metadata_for_record_ids(:requesters, [@itsm_requester1.id, @itsm_requester2.id])
          expect(result.size).to eq(2)
          verify_entity_metadata(result, @itsm_requester1, [:id, :email, :phone, :helpdesk_agent, :name])
          verify_entity_metadata(result, @itsm_requester2, [:id, :email, :phone, :helpdesk_agent, :name])
          expect(result[@itsm_requester1.id].key?(:belongs_to_workspaces)).to be_falsey
          expect(result[@itsm_requester1.id].key?(:contract_privilege)).to be_falsey
        end

        it '#should verify entity metadata for requester ids with include_workspace_data & include_contract_privilege' do
          result = dummy_class.entity_metadata_for_record_ids(:requesters, [@itsm_requester1.id], blueprint_options: { include_workspace_data: true, include_contract_privilege: true, show_deactivated_name: true })
          expect(result.size).to eq(1)
          verify_entity_metadata(result, @itsm_requester1, [:id, :email, :phone, :helpdesk_agent])
          expect(result[@itsm_requester1.id][:name]).to eq(@itsm_requester1.deactivated_name)
          expect(result[@itsm_requester1.id][:belongs_to_workspaces][0][:id]).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          expect(result[@itsm_requester1.id][:contract_privilege]).to eq(@itsm_requester1.privilege?(:view_contracts))
        end
      end

      context '#agents' do
        it '#should verify entity metadata for agent\'s user ids without include_workspace_data' do
          result = dummy_class.entity_metadata_for_record_ids(:agents, [@itsm_agent1.id, @itsm_agent2.id])
          expect(result.size).to eq(2)
          verify_entity_metadata(result, @itsm_agent1, [:id, :email, :phone, :helpdesk_agent, :name])
          verify_entity_metadata(result, @itsm_agent2, [:id, :email, :phone, :helpdesk_agent, :name])
          expect(result[@itsm_agent1.id].key?(:belongs_to_workspaces)).to be_falsey
          expect(result[@itsm_agent1.id].key?(:contract_privilege)).to be_falsey
        end

        it '#should verify entity metadata for agent\'s user ids with include_workspace_data & include_contract_privilege' do
          result = dummy_class.entity_metadata_for_record_ids(:agents, [@itsm_agent1.id], blueprint_options: { include_workspace_data: true, include_contract_privilege: true, show_deactivated_name: true })
          expect(result.size).to eq(1)
          verify_entity_metadata(result, @itsm_agent1, [:id, :email, :phone, :helpdesk_agent])
          expect(result[@itsm_agent1.id][:name]).to eq(@itsm_agent1.deactivated_name)
          expect(result[@itsm_agent1.id][:belongs_to_workspaces][0][:id]).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          expect(result[@itsm_agent1.id][:contract_privilege]).to eq(@itsm_agent1.privilege?(:view_contracts))
        end
      end

      context '#locations' do
        it '#should verify entity metadata for location ids without include_workspace_data' do
          result = dummy_class.entity_metadata_for_record_ids(:locations, [@itsm_location1.id, @itsm_location2.id])
          expect(result.size).to eq(2)
          verify_entity_metadata(result, @itsm_location1, [:id, :name])
          verify_entity_metadata(result, @itsm_location2, [:id, :name])
          expect(result[@itsm_location1.id].key?(:workspace)).to be_falsey
        end

        it '#should verify entity metadata for location ids with include_workspace_data' do
          result = dummy_class.entity_metadata_for_record_ids(:locations, [@itsm_location1.id], blueprint_options: { include_workspace_data: true })
          expect(result.size).to eq(1)
          verify_entity_metadata(result, @itsm_location1, [:id, :name])
          expect(result[@itsm_location1.id][:workspace][:name]).to eq(@itsm_location1.workspace.name)
        end
      end

      context '#departments' do
        it '#should verify entity metadata for departments ids without include_workspace_data' do
          result = dummy_class.entity_metadata_for_record_ids(:departments, [@itsm_department1.id, @itsm_department2.id])
          expect(result.size).to eq(2)
          verify_entity_metadata(result, @itsm_department1, [:id, :name])
          verify_entity_metadata(result, @itsm_department2, [:id, :name])
          expect(result[@itsm_department1.id].key?(:workspace)).to be_falsey
        end

        it '#should verify entity metadata for departments ids with include_workspace_data' do
          result = dummy_class.entity_metadata_for_record_ids(:departments, [@itsm_department1.id], blueprint_options: { include_workspace_data: true })
          expect(result.size).to eq(1)
          verify_entity_metadata(result, @itsm_department1, [:id, :name])
          expect(result[@itsm_department1.id][:workspace][:name]).to eq(@itsm_department1.workspace.name)
        end
      end

      context '#requester_groups' do
        it '#should verify entity metadata for requester_groups ids without include_workspace_data' do
          result = dummy_class.entity_metadata_for_record_ids(:requester_groups, [@itsm_requester_group1.id, @itsm_requester_group2.id])
          expect(result.size).to eq(2)
          verify_entity_metadata(result, @itsm_requester_group1, [:id, :name, :workspace_id])
          verify_entity_metadata(result, @itsm_requester_group2, [:id, :name, :workspace_id])
          expect(result[@itsm_requester_group1.id].key?(:workspace)).to be_falsey
        end

        it '#should verify entity metadata for location ids with include_workspace_data & include_requester_email' do
          result = dummy_class.entity_metadata_for_record_ids(:requester_groups, [@itsm_requester_group1.id], additional_associations: [:requesters], blueprint_options: { include_workspace_data: true, include_requester_email: true, type: 'rg' })
          expect(result.size).to eq(1)
          verify_entity_metadata(result, @itsm_requester_group1, [:id, :name, :workspace_id])
          expect(result[@itsm_requester_group1.id][:workspace][:name]).to eq(@itsm_requester_group1.workspace.name)
          expect(result[@itsm_requester_group1.id][:email]).to eq(@itsm_requester_group1.requesters.collect(&:email))
          expect(result[@itsm_requester_group1.id][:type]).to eq('rg')
        end
      end
    end

    describe '#lookup_entity_metadata' do
      it 'should verify the entity metadata for agent datasource' do
        result = dummy_class.lookup_entity_metadata(3, [@itsm_agent1.id])
        verify_entity_metadata(result, @itsm_agent1, [:id, :email, :phone, :helpdesk_agent, :name])
      end
    end
  end

  describe '#MSPLookupDataHelperMethods', account_mode: :msp do
    before_all do
      @msp_primary_workspace = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      @msp_global_workspace = @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

      # requester creation
      @msp_requester1 = add_new_user(@account, workspace_id: @msp_primary_workspace.display_id)
      @msp_requester2 = add_new_user(@account, workspace: @msp_global_workspace.display_id)

      # agent creation
      @msp_agent1 = add_new_user(@account, {helpdesk_agent: true, workspace_id: @msp_global_workspace.display_id})
      @msp_agent1.save
      @msp_agent2 = add_new_user(@account, {helpdesk_agent: true, workspace_id: @msp_global_workspace.display_id})
      @msp_agent2.save

      # location creation
      @msp_location1 = @account.cmdb_locations.create(name: Faker::Name.name, workspace_id: @msp_primary_workspace.display_id)
      @msp_location2 = @account.cmdb_locations.create(name: Faker::Name.name, workspace_id: @msp_primary_workspace.display_id)

      # department creation
      @msp_department1 = @account.departments.create(name: Faker::Name.name, workspace_id: @msp_primary_workspace.display_id)
      @msp_department2 = @account.departments.create(name: Faker::Name.name, workspace_id: @msp_primary_workspace.display_id)

      # requester group creation
      @msp_requester_group1 = create_requester_group(@account)
      @msp_requester_group2 = create_requester_group(@account)

      @archived_workspace = create_workspace(primary: false)
      @archived_ws_location1 = @account.cmdb_locations.create(name: Faker::Name.name, workspace_id: @archived_workspace.display_id)
      @archived_ws_requester1 = add_new_user(@account, workspace_id: @archived_workspace.display_id)
      @archived_workspace.update( state: Workspace::WORKSPACE_STATE[:archived])

      Account.reset_current_account
    end

    describe '#entity_metadata_for_records' do
      it 'should verify the entity metadata for list of records' do
        result = dummy_class.entity_metadata_for_records([@msp_agent1], { include_workspace_data: true })
        verify_entity_metadata(result, @msp_agent1, [:id, :email, :phone, :helpdesk_agent, :name])
        expect(result[@msp_agent1.id][:belongs_to_workspaces][0][:name]).to eq(@msp_global_workspace.name)
      end
    end

    describe '#entity_metadata_for_record_ids' do
      context '#invalid' do
        it 'should return empty array if entity_name is invalid' do
          expect(dummy_class.entity_metadata_for_record_ids(:dummy, [@msp_location1.id])).to eq({})
        end

        it 'should return empty result if ids is blank' do
          expect(dummy_class.entity_metadata_for_record_ids(:requesters, [])).to eq({})
        end
      end

      context '#requesters' do
        it 'should get entity metadata for requester ids without include workspace data' do
          result = dummy_class.entity_metadata_for_record_ids(:requesters, [@msp_requester1.id, @msp_requester2.id])
          expect(result.size).to eq(2)
          verify_entity_metadata(result, @msp_requester1, [:id, :email, :phone, :helpdesk_agent, :name])
          verify_entity_metadata(result, @msp_requester2, [:id, :email, :phone, :helpdesk_agent, :name])
          expect(result[@msp_requester1.id].key?(:belongs_to_workspaces)).to be_falsey
          expect(result[@msp_requester1.id].key?(:contract_privilege)).to be_falsey
        end

        it 'should get entity metadata for requester ids with include worksapce data & include_contract_privilege' do
          result = dummy_class.entity_metadata_for_record_ids(:requesters, [@msp_requester1.id], blueprint_options: { include_workspace_data: true, include_contract_privilege: true, show_deactivated_name: true })
          expect(result.size).to eq(1)
          verify_entity_metadata(result, @msp_requester1, [:id, :email, :phone, :helpdesk_agent])
          expect(result[@msp_requester1.id][:name]).to eq(@msp_requester1.deactivated_name)
          expect(result[@msp_requester1.id][:belongs_to_workspaces][0][:name]).to eq(@msp_primary_workspace.name)
        end
      end

      context '#agents' do
        it '#should verify entity metadata for agent\'s user ids without include_workspace_data' do
          result = dummy_class.entity_metadata_for_record_ids(:agents, [@msp_agent1.id, @msp_agent2.id])
          expect(result.size).to eq(2)
          verify_entity_metadata(result, @msp_agent1, [:id, :email, :phone, :helpdesk_agent, :name])
          verify_entity_metadata(result, @msp_agent2, [:id, :email, :phone, :helpdesk_agent, :name])
          expect(result[@msp_agent1.id].key?(:belongs_to_workspaces)).to be_falsey
          expect(result[@msp_agent1.id].key?(:contract_privilege)).to be_falsey
        end

        it '#should verify entity metadata for agent\'s user ids with include_workspace_data & include_contract_privilege' do
          result = dummy_class.entity_metadata_for_record_ids(:agents, [@msp_agent1.id], blueprint_options: { include_workspace_data: true, include_contract_privilege: true, show_deactivated_name: true })
          expect(result.size).to eq(1)
          verify_entity_metadata(result, @msp_agent1, [:id, :email, :phone, :helpdesk_agent])
          expect(result[@msp_agent1.id][:name]).to eq(@msp_agent1.deactivated_name)
          expect(result[@msp_agent1.id][:belongs_to_workspaces][0][:name]).to eq(@msp_global_workspace.name)
          expect(result[@msp_agent1.id][:contract_privilege]).to eq(@msp_agent1.privilege?(:view_contracts))
        end
      end

      context '#locations' do
        it '#should verify entity metadata for location ids without include_workspace_data' do
          result = dummy_class.entity_metadata_for_record_ids(:locations, [@msp_location1.id, @msp_location2.id])
          expect(result.size).to eq(2)
          verify_entity_metadata(result, @msp_location1, [:id, :name])
          verify_entity_metadata(result, @msp_location2, [:id, :name])
          expect(result[@msp_location1.id].key?(:workspace)).to be_falsey
        end

        it '#should verify entity metadata for location ids with include_workspace_data' do
          result = dummy_class.entity_metadata_for_record_ids(:locations, [@msp_location1.id], blueprint_options: { include_workspace_data: true })
          expect(result.size).to eq(1)
          verify_entity_metadata(result, @msp_location1, [:id, :name])
          expect(result[@msp_location1.id][:workspace][:name]).to eq(@msp_primary_workspace.name)
        end
      end

      context '#departments' do
        it '#should verify entity metadata for department ids without include_workspace_data' do
          result = dummy_class.entity_metadata_for_record_ids(:departments, [@msp_department1.id, @msp_department2.id])
          expect(result.size).to eq(2)
          verify_entity_metadata(result, @msp_department1, [:id, :name])
          verify_entity_metadata(result, @msp_department2, [:id, :name])
          expect(result[@msp_department1.id].key?(:workspace)).to be_falsey
        end

        it '#should verify entity metadata for department ids with include_workspace_data' do
          result = dummy_class.entity_metadata_for_record_ids(:departments, [@msp_department1.id], blueprint_options: { include_workspace_data: true })
          expect(result.size).to eq(1)
          verify_entity_metadata(result, @msp_department1, [:id, :name])
          expect(result[@msp_department1.id][:workspace][:name]).to eq(@msp_primary_workspace.name)
        end
      end

      context '#requesters_groups' do
        it '#should verify entity metadata for requester_groups ids without include_workspace_data' do
          result = dummy_class.entity_metadata_for_record_ids(:requester_groups, [@msp_requester_group1.id, @msp_requester_group2.id])
          expect(result.size).to eq(2)
          verify_entity_metadata(result, @msp_requester_group1, [:id, :name, :workspace_id])
          verify_entity_metadata(result, @msp_requester_group2, [:id, :name, :workspace_id])
          expect(result[@msp_requester_group1.id].key?(:workspace)).to be_falsey
          expect(result[@msp_requester_group1.id].key?(:email)).to be_falsey
        end

        it '#should verify entity metadata for requester_groups ids with include_workspace_data & include_requester_email' do
          result = dummy_class.entity_metadata_for_record_ids(:requester_groups, [@msp_requester_group1.id], additional_associations: [:requesters], blueprint_options: { include_workspace_data: true, include_requester_email: true, type: 'rg' })
          expect(result.size).to eq(1)
          verify_entity_metadata(result, @msp_requester_group1, [:id, :name, :workspace_id])
          expect(result[@msp_requester_group1.id][:workspace][:name]).to eq(@msp_requester_group1.workspace.name)
          expect(result[@msp_requester_group1.id][:email]).to eq(@msp_requester_group1.requesters.collect(&:email))
          expect(result[@msp_requester_group1.id][:type]).to eq('rg')
        end
      end

    end

    describe '#lookup_entity_metadata' do
      context '#invalid' do
        it 'should return empty result if datasource is invalid' do
          expect(dummy_class.lookup_entity_metadata(-1, [1, 2, 3])).to eq({})
        end
      end

      it 'should verify the entity metadata for location datasource' do
        result = dummy_class.lookup_entity_metadata(1, [@msp_location1.id], { include_workspace_data: true })
        verify_entity_metadata(result, @msp_location1, [:id, :name])
        expect(result[@msp_location1.id][:workspace][:name]).to eq(@msp_primary_workspace.name)
      end

      it 'should verify the entity metadata for all_users datasource' do
        result = dummy_class.lookup_entity_metadata(5, [@msp_agent1.id, @msp_requester1.id], { include_workspace_data: true })
        verify_entity_metadata(result, @msp_agent1, [:id, :email, :phone, :helpdesk_agent, :name])
        verify_entity_metadata(result, @msp_requester1, [:id, :email, :phone, :helpdesk_agent, :name])
        expect(result[@msp_agent1.id][:belongs_to_workspaces][0][:name]).to eq(@msp_global_workspace.name)
        expect(result[@msp_requester1.id][:belongs_to_workspaces][0][:name]).to eq(@msp_primary_workspace.name)
      end
    end

    describe '#load_records' do
      it '#should return empty array if ids is blank' do
        expect(dummy_class.send(:load_records, :users, [], []))
      end

      it '#should fetch load records' do
        load_records = dummy_class.send(:load_records, :users, [@msp_agent1.id], [])
        expect(load_records.size).to eq(1)
      end
    end

    describe '#presentable_data' do
      it '#should return empty hash if records is empty' do
        expect(dummy_class.send(:presentable_data, [], {})).to eq({})
      end

      it '#should return meta data in presentable format' do
        result = dummy_class.send(:presentable_data, [@msp_agent1], {})
        verify_entity_metadata(result, @msp_agent1, [:id, :email, :phone, :helpdesk_agent, :name])
      end

      it '#should skip record if record belongs to deleted client' do
        result = dummy_class.send(:presentable_data, [@msp_location1, @archived_ws_location1], { include_workspace_data: true }, :locations)
        expect(result).to include(@msp_location1.id)
        expect(result).not_to include(@archived_ws_location1.id)
      end
    end

    describe '#record_belongs_to_deleted_client?' do
      it 'should return false if workspace_association is empty for the given entity_name' do
        expect(dummy_class.send(:record_belongs_to_deleted_client?, @msp_location1, nil)).to be_falsey
      end

      it 'should return false if record doesnt belongs to a deleted client' do
        expect(dummy_class.send(:record_belongs_to_deleted_client?, @msp_location1, :locations)).to be_falsey
      end

      it 'should return true if record belongs to a deleted client for workspace association' do
        expect(dummy_class.send(:record_belongs_to_deleted_client?, @archived_ws_location1, :locations)).to be_truthy
      end

      it 'should return true if record belongs to a deleted client for member_workspaces association' do
        expect(dummy_class.send(:record_belongs_to_deleted_client?, @archived_ws_requester1, :requesters)).to be_truthy
      end

    end

    describe '#fetch_workspace' do
      it 'should return workspace if record has workspace_association is :workspace' do
        ws = dummy_class.send(:fetch_workspace, @msp_location1, :workspace)
        expect(ws.id).to be(@msp_location1.workspace.id)
      end

      it 'should return first workspace if record has workspace_association is :member_workspace' do
        ws = dummy_class.send(:fetch_workspace, @msp_agent1, :member_workspaces)
        expect(ws.id).to be(@msp_agent1.member_workspaces.first.id)
      end

      it 'should return nil if workspace_association for unknown value' do
        ws = dummy_class.send(:fetch_workspace, @msp_location1, nil)
        expect(ws).to be_nil
      end
    end
  end

  def verify_entity_metadata(result, record, expected_fields)
    id = record.id
    metadata = result[id]

    expected_fields.each do |field|
      expect(metadata[field]).to eq(record.send(field))
    end
  end
end
