# frozen_string_literal: true
RSpec.describe Helpdesk::Filters::CustomPostIncidentReportFilterMethods do
  include described_class
  include UsersHelper
  include WorkspacesHelper

  before { @agent.make_current }
  before_all do
    user = add_test_agent(Account.current)
    user.make_current
  end

  # User.reset_current runs only for controller specs in spec_helper; avoid leaking User.current to
  # other files in the same process (e.g. components_ticket1 batch).
  after(:all) do
    User.reset_current
  end

  describe '#get_module_name' do
    it 'returns :post_incident_report' do
      expect(get_module_name).to eq(:post_incident_report)
    end
  end

  describe '#handle_special_values' do
    let(:condition) { double('condition', key: 'workspace_id', container: double('container', value: '0', values: [''])) }

    context 'when condition is valid and includes zero' do
      let(:condition) { double('condition', key: 'workspace_id', container: double('container', value: '0', values: [''])) }

      it 'modifies the condition' do
        handle_special_values(condition, {})
        expect(condition.container.values[0]).not_to eq('0')
      end
    end

    context 'when condition is valid and includes non zero value' do
      let(:condition) { double('condition', key: 'workspace_id', container: double('container', value: [primary_workspace.display_id], values: [''])) }

      it 'modifies the condition' do
        handle_special_values(condition, {})
        expect(condition.container.values[0]).to eq(primary_workspace.display_id.to_s)
      end
    end

    context 'when condition is invalid' do
      let(:condition) { double('condition', key: 'invalid', container: double('container', value: 'invalid', values: [''])) }

      it 'it returns empty' do
        handle_special_values(condition, {})
        expect(condition.container.values[0]).to be_empty
      end
    end
  end

  describe '#fetch_condition_type' do
    let(:condition_updated_by) { double('condition', key: 'updated_by') }
    let(:condition_workspace_id) { double('condition', key: 'workspace_id') }
    let(:condition_cmdb_item_id) { double('condition', key: 'cmdb_requests.item_id') }
    let(:condition_invalid) { double('condition', key: 'invalid') }

    it 'returns :user for "updated_by" key' do
      expect(fetch_condition_type(condition_updated_by)).to eq(:user)
    end

    it 'returns :workspace_id for "workspace_id" key' do
      expect(fetch_condition_type(condition_workspace_id)).to eq(:workspace_id)
    end

    it 'returns :asset_display_id for "cmdb_requests.item_id" key' do
      expect(fetch_condition_type(condition_cmdb_item_id)).to eq(:asset_display_id)
    end

    it "returns nil if key doesn't match" do
      expect(fetch_condition_type(condition_invalid)).to be_nil
    end
  end

  describe '#handle_default_field_values' do
    context 'when field name is user' do
      it 'returns array of user ids' do
        expect(handle_default_field_values(:user, %w(0 1))).to eq([User.current.id, '1'])
      end
    end

    context 'when field name is workspace_id' do
      it 'returns array of -2 if it is a global workspace' do
        expect(handle_default_field_values(:workspace_id, ['0'])).not_to include(['-2'])
      end

      it 'returns array of workspace_id if user has permission' do
        expect(handle_default_field_values(:workspace_id, [primary_workspace.display_id])).not_to include([primary_workspace.display_id])
      end
    end

    context 'when field name is asset_display_id' do
      it 'returns array of asset ids' do
        display_id = '123'
        asset_ids = [1]
        allow(Cmdb::ConfigItem).to receive(:where).with(display_id: display_id).and_return(double(ids: asset_ids))
        expect(handle_default_field_values(:asset_display_id, display_id)).to eq(asset_ids)
      end
    end

    context 'when field name doesnt matches the condition' do
      it 'returns -2' do
        expect(handle_default_field_values(:invalid, ['0'])).to eq(['-2'])
      end
    end
  end

  describe '#asset_id_by' do
    it 'returns asset IDs for given display ID' do
      display_id = '123'
      asset_ids = [1]
      allow(Cmdb::ConfigItem).to receive(:where).with(display_id: display_id).and_return(double(ids: asset_ids))
      expect(asset_id_by(display_id)).to eq(asset_ids)
    end
  end

  describe '#handle_workspace_condition' do
    it 'excludes global workspace display ID from values' do
      values = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s]
      expect(handle_workspace_condition(values)).not_to include(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s)
    end

    it 'returns the value if global workspace display ID is not present' do
      values = [primary_workspace.display_id.to_s]
      expect(handle_workspace_condition(values)).to eq([primary_workspace.display_id.to_s])
    end
  end
end
