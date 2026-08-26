# frozen_string_literal: true
require 'spec_helper'

module Itil
  RSpec.describe ItTasksController, type: :controller, v2_controller: true do
    include ControllerTestHelper
    include TaskHelper
    routes { Task::Engine.routes }

    before { setup }

    describe '#filtered_index' do
      before(:each) do
        stub_private_api
        @agent.make_current
      end

      after(:each) do
        stub_public_api
      end

      def before_all
        @query = [
          { condition: 'planned', operator: 'is', ff_name: 'default', value: 'false' },
          { condition: 'status', operator: 'is_in', ff_name: 'default', value: '1' }
        ]
      end

      it 'should return count based on the filter params', focus: true do
        query = [
          { condition: 'planned', operator: 'is', ff_name: 'default', value: 'false' },
          { condition: 'status', operator: 'is_in', ff_name: 'default', value: '1' }
        ]
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
        post :filtered_index, params: controller_params(version: 'private', format: :json, only: 'count', data_hash: query)[:params]
        assert_response(200)
      end

      it 'should list tasks based on the filter params ', focus: true do
        query = [
          { condition: 'planned', operator: 'is', ff_name: 'default', value: 'false' },
          { condition: 'status', operator: 'is_in', ff_name: 'default', value: '1' }
        ]
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
        post :filtered_index, params: controller_params(version: 'private', format: :json, data_hash: query)[:params]
        assert_response(200)
      end
    end
  end
end
