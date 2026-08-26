# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::TicketField do
  let(:helper) { described_class }

  describe '.allowed_keys' do
    let(:base_keys) do
      %i[location_field_type ws_level_datasource_ids user_model_datasource_ids dept_loc_datasource_id data_sources data_sources_without_assets static_fields disabled_global_field workspace_for_agent_field ticket_template_field_visibility ticket_template_visibility_text data_source_by_model itam_data_sources]
    end
    it 'returns the array of base allowed keys when itam is not powered from Device42' do
      allow(Account.current).to receive(:itam_powered_from_device42?).and_return(false)
      expect(helper.send(:allowed_keys)).to eq(base_keys)
    end

  end

  describe '.itsm_location_field_type' do
    it 'returns nil' do
      expect(helper.send(:itsm_location_field_type)).to be_nil
    end
  end

  describe '.msp_location_field_type' do
    it 'returns "custom_lookup"' do
      expect(helper.send(:msp_location_field_type)).to eq('custom_lookup')
    end
  end

  describe '.itsm_ws_level_datasource_ids' do
    it 'returns an empty array' do
      expect(helper.send(:itsm_ws_level_datasource_ids)).to be_empty
    end
  end

  describe '.msp_ws_level_datasource_ids' do
    it 'returns an array of the first elements from msp_data_sources' do
      expected_ids = helper.send(:msp_data_sources).map(&:first)
      expect(helper.send(:msp_ws_level_datasource_ids)).to eq(expected_ids)
    end
  end

  describe '.itsm_user_model_datasource_ids' do
    it 'returns an empty array' do
      expect(helper.send(:itsm_user_model_datasource_ids)).to be_empty
    end
  end

  describe '.msp_user_model_datasource_ids' do
    it 'returns an array of ids where the model is "User"' do
      expected_ids = helper.send(:msp_data_sources).filter_map { |id, _, _, model, _| id if model == 'User' }
      expect(helper.send(:msp_user_model_datasource_ids)).to eq(expected_ids)
    end
  end

  describe '.itsm_dept_loc_datasource_id' do
    it 'returns an empty array' do
      expect(helper.send(:itsm_dept_loc_datasource_id)).to be_empty
    end
  end

  describe '.msp_dept_loc_datasource_id' do
    it 'returns an array of ids where the model is "Itil::Department" or "Cmdb::Location"' do
      expected_ids = helper.send(:msp_data_sources).filter_map { |id, _, _, model, _| id if model == 'Itil::Department' || model == 'Cmdb::Location' }
      expect(helper.send(:msp_dept_loc_datasource_id)).to eq(expected_ids)
    end
  end

  describe '.itsm_data_sources' do
    it 'returns LookupFields::Constants::DATA_SOURCES' do
      expect(helper.send(:itsm_data_sources)).to eq(LookupFields::Constants::DATA_SOURCES)
    end
  end

  describe '.msp_data_sources' do
    it 'returns the correct data sources' do
      expected_data_sources = [
        [1, :locations, [], 'Cmdb::Location', :cmdb_locations, :cmdb_locations],
        [2, :requesters, %i(requester_group_id), 'User', :requesters, :associated_users],
        [3, :agents, %i(agent_group_id), 'User', :users, :global_agents],
        [5, :all_users, [], 'User', :users, :associated_users],
        [6, :departments, [], 'Itil::Department', :departments, :departments],
      ]
      expect(helper.send(:msp_data_sources)).to eq(expected_data_sources)
    end

    context 'when the module name is service catalog' do
      it 'returns the expected data sources' do
        expected_data_sources = [
          [1, :locations, [], 'Cmdb::Location', :cmdb_locations, :cmdb_locations],
          [2, :requesters, %i(department_id location_id requester_group_id), 'User', :requesters, :associated_users],
          [3, :agents, %i(department_id location_id agent_group_id), 'User', :users, :global_agents],
          [5, :all_users, %i(department_id location_id), 'User', :users, :associated_users],
          [6, :departments, [], 'Itil::Department', :departments, :departments],
        ]
        expect(helper.send(:msp_data_sources, 'service_catalog')).to eq(expected_data_sources)
      end
    end
  end

  describe '.itsm_data_sources_without_assets' do
    it 'returns LookupFields::Constants::DATA_SOURCES_WITHOUT_ASSETS' do
      expect(helper.send(:itsm_data_sources_without_assets)).to eq(LookupFields::Constants::DATA_SOURCES_WITHOUT_ASSETS)
    end
  end

  describe '.msp_data_sources_without_assets' do
    it 'returns the same as msp_data_sources' do
      expect(helper.send(:msp_data_sources_without_assets)).to eq(helper.send(:msp_data_sources))
    end
  end

  describe '.msp_disabled_global_field' do
    let(:field) { double('Field') }
    let(:current_ws) { double('Workspace') }

    before do
      allow(field).to receive_message_chain(:workspace, :try)
      allow(current_ws).to receive(:try)
    end

    context 'when field.workspace is global and current_ws is not global' do
      it 'returns true' do
        allow(field.workspace).to receive(:try).with(:global_workspace?).and_return(true)
        allow(current_ws).to receive(:try).with(:global_workspace?).and_return(false)
        expect(helper.send(:msp_disabled_global_field, field, current_ws)).to be true
      end
    end

    context 'when field.field_type is "default_workspace"' do
      it 'returns true' do
        allow(field).to receive(:field_type).and_return('default_workspace')
        expect(helper.send(:msp_disabled_global_field, field, current_ws)).to be true
      end
    end

    context 'when neither condition is met' do
      it 'returns false' do
        allow(field.workspace).to receive(:try).with(:global_workspace?).and_return(false)
        allow(current_ws).to receive(:try).with(:global_workspace?).and_return(false)
        allow(field).to receive(:field_type).and_return('custom_field')
        expect(helper.send(:msp_disabled_global_field, field, current_ws)).to be false
      end
    end
  end

  describe '#msp_ticket_template_field_visibility' do
    let(:field) { double('Helpdesk::TicketField') }

    context 'when field_type is not in msp_invisible_fields' do
      let(:field) { double('Helpdesk::TicketField', field_type: 'custom_dropdown') }

      it 'returns nil' do
        expect(helper.send(:msp_ticket_template_field_visibility, field)).to be_nil
      end
    end

    context 'when field_type is custom_lookup' do
      before do
        allow(field).to receive(:field_type).and_return('custom_lookup')
      end

      context 'when data_source matches exception' do
        before do
          allow(field).to receive(:data_source).and_return(LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents])
        end

        it 'returns false' do
          expect(helper.send(:msp_ticket_template_field_visibility, field)).to eq(false)
        end
      end

      context 'when data_source does not match exception' do
        before do
          allow(field).to receive(:data_source).and_return(LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users])
          allow(Workspace).to receive_message_chain(:current, :try).with(:global_workspace?).and_return(true)
        end

        it 'follows the regular field rules' do
          result = helper.send(:msp_ticket_template_field_visibility, field)
          expect(result).to be_truthy
        end
      end
    end

    context 'when field_type has all: true' do
      before do
        allow(field).to receive(:field_type).and_return('all_true_field')
        allow(helper).to receive(:msp_invisible_fields).and_return({
                                                                     all_true_field: { all: true }
                                                                   })
      end

      it 'returns the field_config' do
        result = helper.send(:msp_ticket_template_field_visibility, field)
        expect(result).to be_truthy
      end
    end

    context 'when field_type has global: true and field is in global workspace' do
      before do
        allow(field).to receive(:field_type).and_return('default_department')
        allow(Workspace).to receive_message_chain(:current, :try).with(:global_workspace?).and_return(true)
      end

      it 'returns the field_config' do
        result = helper.send(:msp_ticket_template_field_visibility, field)
        expect(result).to be_truthy
      end
    end

    context 'when field_type has global: true but field is not in global workspace' do
      before do
        allow(field).to receive(:field_type).and_return('default_department')
        allow(field).to receive_message_chain(:workspace, :try).with(:global_workspace?).and_return(false)
      end

      it 'returns nil' do
        expect(helper.send(:msp_ticket_template_field_visibility, field)).to be_nil
      end
    end
  end

  describe '#itsm_ticket_template_visibility_text' do
    context 'when multi workspace mode is enabled' do
      before do
        allow(::Workspace).to receive(:multi_workspace_mode?).and_return(true)
        allow(::Workspace).to receive(:current).and_return(double('Workspace', name: 'Test'))
      end

      it 'returns the correct visibility text' do
        expect(helper.send(:itsm_ticket_template_visibility_text)).to eq('All agents in Test workspace')
      end
    end

    context 'when multi workspace mode is disabled' do
      before do
        allow(::Workspace).to receive(:multi_workspace_mode?).and_return(false)
      end

      it 'returns the default visibility text' do
        expect(helper.send(:itsm_ticket_template_visibility_text)).to eq('All agents')
      end
    end

    describe '#msp_ticket_template_visibility_text' do
      it 'returns the correct visibility text' do
        expect(helper.send(:msp_ticket_template_visibility_text)).to eq('All agents')
      end
    end
  end
end
