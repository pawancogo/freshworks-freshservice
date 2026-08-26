# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DataPopulator::GroupPopulator do
  include WorkspacesHelper
  include UsersHelper

  let(:worker) { described_class.new }

  context 'when environment is production' do
    it 'skips process when environment is production' do
      allow(Rails.env).to receive(:production?).and_return true
      Sidekiq::Testing.inline! do
        args = request_params
        SidekiqWorker.enqueue(Kernel.const_get("DataPopulator::#{args[:data_model_name].camelcase}Populator"), args)
        expect_any_instance_of(FactoryBot).not_to receive(:create_list)
      end
    end
  end

  context 'when environment is not production' do
    before do
      allow(Rails.env).to receive(:production?).and_return false
    end

    context 'when function is itil_requester_group' do
      context 'when itil_requester_group_mapping association is provided in request params' do
        it 'populates itil requester group mapping for each group created' do
          expect { worker.perform(requester_group_params.merge(additional_info: { associations: [{ name: 'itil_requester_group_mapping', count: 1 }] })) }.to change { Itil::RequesterGroupMapping.count }.by(100)
        end

        context 'when there are no more requesters available to map to group' do
          it 'maps only unmapped requesters to group' do
            requester_count = @account.requesters.size
            expect { worker.perform(requester_group_params.merge(batch_count:1, additional_info: { associations: [{ name: 'itil_requester_group_mapping', count: 100 }] })) }.to change { Itil::RequesterGroupMapping.count }.by(requester_count)
          end
        end
      end

      context 'when itil_requester_group_mapping association is not provided in request params' do
        it 'does not populate itil requester group mapping' do
          expect { worker.perform(requester_group_params) }.not_to change { Itil::RequesterGroupMapping.count }
        end
      end
    end

    context 'when function is group' do
      it 'populates group data' do
        expect { worker.perform(request_params) }.to change { Group.count }.by(100)
      end

      context 'when agent_group association is provided in request params' do
        it 'populates agent group for each group created' do
          expect { worker.perform(request_params.merge(additional_info: { associations: [{ name: 'agent_group', count: 1 }] })) }.to change { AgentGroup.count }.by(100)
        end

        context 'when there are no more agents available to map to group' do
          it 'maps only unmapped agents to group' do
            workspace = create_workspace()
            workspace.make_current
            add_test_esm_agent(@account)
            primary_workspace.make_current
            agent_count = Workspace.current.agents.size
            expect { worker.perform(request_params.merge(batch_count:1, additional_info: { associations: [{ name: 'agent_group', count: 100 }] })) }.to change { AgentGroup.count }.by(agent_count)
          end
        end

        context 'when account has multiple workspaces' do
          it 'maps agents from current workspace only' do
            workspace1 = create_workspace({template_type: :it})
            workspace2 = create_workspace({name: 'Test_Workspace_2', template_type: :it})
            workspace1.make_current
            ws_info_one = {
              workspace_info: [
                { workspace_id: workspace1.display_id, observer_of: [], member_of: [], roles: [] }
              ]
            }

            ws_info_two = {
              workspace_info: [
                { workspace_id: workspace2.display_id, observer_of: [], member_of: [], roles: [] }
              ]
            }
            add_test_esm_agent(@account, ws_info_one)
            add_test_esm_agent(@account, ws_info_one)
            add_test_esm_agent(@account, ws_info_two)
            add_test_esm_agent(@account, ws_info_two)
            agent_count = Workspace.current.agents.size
            expect { worker.perform(request_params.merge(batch_count:1, additional_info: { associations: [{ name: 'agent_group', count: 2 }] })) }.to change { AgentGroup.count }.by(agent_count)
          end
        end
      end

      context 'when agent_group association is not provided in request params' do
        it 'does not populate agent group' do
          expect { worker.perform(request_params) }.not_to change { AgentGroup.count }
        end
      end

      context 'when additional_info is provided in args' do
        it 'populates data with additional_info' do
          args = request_params.merge(additional_info: additional_info)
          worker.perform(args)
          recently_created_group = Account.current.groups.last
          expect(recently_created_group.workspace_id).to eql(args[:additional_info][:workspace_id].to_i)
          expect(recently_created_group.description).to eql(args[:additional_info][:description])
        end
      end

      context 'when association is not overridden in derived class' do
        it 'posts a populator failed event to central' do
          expect(worker).to receive(:push_populator_failed_event)
          worker.perform(request_params.merge(additional_info: { associations: [{ name: 'random', count: 1 }] }))
        end
      end
    end
  end

  def request_params
    {
      populator_id: 1234,
      data_model_name: 'group',
      func_name: 'group',
      count: 100,
      batch_count: 100,
      additional_info: {}
    }
  end

  def requester_group_params
    {
      populator_id: 1234,
      data_model_name: 'group',
      func_name: 'itil_requester_group',
      count: 100,
      batch_count: 100,
      additional_info: {}
    }
  end

  def additional_info
    {
      description: 'test desc',
      workspace_id: Workspace.current.id.to_s
    }
  end
end
