# frozen_string_literal: true

require 'spec_helper'

describe DataPopulator::CmdbConfigItemsPopulator do
  setup :activate_authlogic
  include(WorkspacesHelper)
  include GroupHelper

  let(:worker) { described_class.new }
  let_it_be(:ci_type) { FactoryBot.create(:ci_type) }

  it { is_expected.to be_retryable 0 }
  it { is_expected.to be_processed_in :data_populator }

  context 'when environment is production' do
    it 'skips process when environment is production' do
      allow(Rails.env).to receive(:production?).and_return true
      expect_any_instance_of(FactoryBot).not_to receive(:create_list)
    end
  end

  context 'when environment is not production' do
    before do
      allow(Rails.env).to receive(:production?).and_return false
    end

    it 'populates data' do
      expect { worker.perform({ accounts: @account.id, data_model_name: 'cmdb_config_item', func_name: 'cmdb_config_item', count: 10, batch_count: 10, additional_info: {} }) }
        .to change { Cmdb::ConfigItem.count }.by(10)
    end

    context 'when additional_info is provided in args' do
      let_it_be(:group) { create_group(@account, workspace_id: primary_workspace.display_id) }

      before do
        @agent.agent_groups.create(group_id: group.id, observer: false, workspace_id: primary_workspace.display_id)
      end

      it 'populates data with additional_info' do
        args = request_params(params: { group_id: group.id })
        worker.perform(args)
      end
    end

    context 'when agent_id is not provided or random' do
      let_it_be(:group) { create_group(@account, workspace_id: primary_workspace.display_id) }
      let_it_be(:agent) { @agent }

      before do
        agent.agent_groups.create(group_id: group.id, observer: false, workspace_id: primary_workspace.display_id)
      end

      it 'populates data with random agent from group' do
        args = request_params.merge(additional_info: { group_id: group.id.to_s, agent_id: 'random' })
        expect { worker.perform(args) }.to change(Cmdb::ConfigItem, :count).by(10)
        expect(Account.current.config_items.last.agent_id).to eq agent.id
      end

      it 'populates data with random agent when agent_id is nil' do
        args = request_params.merge(additional_info: { group_id: group.id.to_s })
        expect { worker.perform(args) }.to change(Cmdb::ConfigItem, :count).by(10)
        expect(Account.current.config_items.last.agent_id).to eq agent.id
      end
    end

    context 'when ci_type_id is provided as random' do
      it 'populates data with random ci_type_id' do
        args = request_params.merge(additional_info: { ci_type_id: 'random' })
        expect { worker.perform(args) }.to change(Cmdb::ConfigItem, :count).by(10)
      end
    end

    context 'when ci_type_id value is provided in additional_info' do
      it 'populates data with provided ci_type_id' do
        args = request_params.merge(additional_info: { ci_type_id: ci_type.id.to_s })
        expect { worker.perform(args) }.to change(Cmdb::ConfigItem, :count).by(10)
        expect(Account.current.config_items.last.ci_type_id).to eq ci_type.id
      end
    end

    context 'when ci_type_id is not provided in additional info' do
      it 'populates data with random ci_type_id' do
        expect { worker.perform(request_params.merge(additional_info: {})) }.to change(Cmdb::ConfigItem, :count).by(10)
      end
    end

    it 'populates data with cmdb_ci_level_0_fields' do
      expect { worker.perform(request_params.merge(batch_count: 2, additional_info: {})) }.to change(Cmdb::CiLevel_0Field, :count).by(2)
    end
  end

  def request_params(params: {})
    group_id = params[:group_id]
    {
      populator_id: 1234,
      count: 1,
      data_model_name: 'cmdb',
      func_name: 'cmdb_config_item',
      accounts: @account.id,
      batch_count: 10,
      additional_info: {
        author_id: @agent.id.to_s,
        author_type: 'User',
        impact: 1,
        ci_type_id: ci_type.id.to_s,
        department_id: '5',
        agent_id: @agent.id.to_s,
        group_id: group_id&.to_s
      }
    }
  end
end
