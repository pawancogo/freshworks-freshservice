# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Admin::WorkspacesController, type: :controller, v2_controller: true do
  include ::ControllerTestHelper
  include ::RolesHelper
  include ::AgentHelper
  include ::UsersTestHelper

  before do
    setup
    login_as(@agent)
    stub_private_api
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
  end

  before_all do
    @account = @account.make_current
    @agent.make_current
    @primary_ws = Workspace.find_by(primary: true)
    @global_ws  = Workspace.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
  end

  def default_risk_mapping
    Workspace::Constants::DEFAULT_CHANGE_RISK_MAPPING
  end

  def set_risk_mapping(workspace, mapping)
    workspace.update!(preferences: (workspace.reload.preferences || {}).merge(change_risk_mapping: mapping))
    workspace.reload
  end

  describe '#risk_threshold' do
    before do
      set_risk_mapping(@primary_ws, default_risk_mapping)
    end

    it 'returns the default mapping with range fixed between 0 and 100',
        testID: %w[61813645 61813646] do
      get :risk_threshold, params: construct_params(id: @primary_ws.display_id)[:params]

      expect(response).to have_http_status(:ok)
      json    = JSON.parse(response.body)
      mapping = json['change_risk_mapping']

      expect(mapping).to be_present
      expect(mapping['1']).to eq([0, 25])
      expect(mapping['2']).to eq([26, 50])
      expect(mapping['3']).to eq([51, 75])
      expect(mapping['4']).to eq([76, 100])
      expect(mapping['1'][0]).to eq(0)
      expect(mapping['4'][1]).to eq(100)
    end

    it 'returns 403 when the user lacks view_change_risk_level privilege',
        testID: '61813696' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)

      get :risk_threshold, params: construct_params(id: @primary_ws.display_id)[:params]

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe '#update_risk_threshold' do

    it 'saves custom thresholds in a local workspace and returns updated mapping',
        testID: %w[61813655 61813659] do
      mapping = { 1 => [0, 20], 2 => [21, 50], 3 => [51, 80], 4 => [81, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:ok)
      json  = JSON.parse(response.body)
      saved = json['change_risk_mapping']
      expect(saved['1']).to eq([0, 20])
      expect(saved['2']).to eq([21, 50])
      expect(saved['3']).to eq([51, 80])
      expect(saved['4']).to eq([81, 100])
    end

    it 'returns consistent mapping when the same configuration is saved multiple times',
        testID: '61813702' do
      mapping = { 1 => [0, 20], 2 => [21, 50], 3 => [51, 80], 4 => [81, 100] }
      base_params = construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params]

      5.times do
        put :update_risk_threshold, params: base_params, as: :json
        expect(response).to have_http_status(:ok), -> { "status=#{response.status} body=#{response.body}" }
      end

      saved = JSON.parse(response.body)['change_risk_mapping']
      expect(saved['1']).to eq([0, 20])
      expect(saved['2']).to eq([21, 50])
      expect(saved['3']).to eq([51, 80])
      expect(saved['4']).to eq([81, 100])

      get :risk_threshold, params: construct_params(id: @primary_ws.display_id)[:params]
      expect(response).to have_http_status(:ok)
      fetched = JSON.parse(response.body)['change_risk_mapping']
      expect(fetched['1']).to eq([0, 20])
      expect(fetched['2']).to eq([21, 50])
      expect(fetched['3']).to eq([51, 80])
      expect(fetched['4']).to eq([81, 100])
    end

    it 'saves custom thresholds in the global workspace', testID: '61813658' do
      allow_any_instance_of(described_class).to receive(:scoper) { Account.current.workspaces }
      global_ws = @global_ws
      allow_any_instance_of(described_class).to receive(:load_object) do |ctrl|
        ctrl.instance_variable_set(:@item, global_ws)
      end
      mapping = { 1 => [0, 30], 2 => [31, 60], 3 => [61, 85], 4 => [86, 100] }
      put :update_risk_threshold,
          params: construct_params(id: @global_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json
      expect(response).to have_http_status(:ok)
      json  = JSON.parse(response.body)
      saved = json['change_risk_mapping']
      expect(saved['1']).to eq([0, 30])
      expect(saved['4']).to eq([86, 100])
    end

    it 'verifies Medium start is Low end + 1 after saving custom Low end',
        testID: %w[61813649 61813652] do
      mapping = { 1 => [0, 30], 2 => [31, 60], 3 => [61, 85], 4 => [86, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:ok)
      saved = JSON.parse(response.body)['change_risk_mapping']
      expect(saved['1'][1]).to eq(30)
      expect(saved['2'][0]).to eq(31)
    end

    it 'verifies High start is Medium end + 1 after saving custom Medium end',
        testID: %w[61813650 61813653] do
      mapping = { 1 => [0, 25], 2 => [26, 55], 3 => [56, 80], 4 => [81, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:ok)
      saved = JSON.parse(response.body)['change_risk_mapping']
      expect(saved['2'][1]).to eq(55)
      expect(saved['3'][0]).to eq(56)
    end

    it 'verifies Very High start is High end + 1 after saving custom High end',
        testID: %w[61813651 61813654] do
      mapping = { 1 => [0, 25], 2 => [26, 50], 3 => [51, 80], 4 => [81, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:ok)
      saved = JSON.parse(response.body)['change_risk_mapping']
      expect(saved['3'][1]).to eq(80)
      expect(saved['4'][0]).to eq(81)
    end

    it 'persists updated thresholds so a subsequent GET reflects the new values',
        testID: %w[61813656 61813687] do
      mapping = { 1 => [0, 30], 2 => [31, 60], 3 => [61, 85], 4 => [86, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json
      expect(response).to have_http_status(:ok), -> { "status=#{response.status} body=#{response.body}" }

      get :risk_threshold, params: construct_params(id: @primary_ws.display_id)[:params]
      expect(response).to have_http_status(:ok), -> { "status=#{response.status} body=#{response.body}" }

      saved = JSON.parse(response.body)['change_risk_mapping']
      expect(saved['1']).to eq([0, 30])
      expect(saved['2']).to eq([31, 60])
      expect(saved['3']).to eq([61, 85])
      expect(saved['4']).to eq([86, 100])
    end

    it 'retains saved risk thresholds after simulated logout and login (GET returns persisted values)',
        testID: '61813703' do
      mapping = { 1 => [0, 28], 2 => [29, 58], 3 => [59, 88], 4 => [89, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json
      expect(response).to have_http_status(:ok)

      @request.env.delete('HTTP_AUTHORIZATION')
      login_as(@agent)

      get :risk_threshold, params: construct_params(id: @primary_ws.display_id)[:params]
      expect(response).to have_http_status(:ok)

      saved = JSON.parse(response.body)['change_risk_mapping']
      expect(saved['1']).to eq([0, 28])
      expect(saved['2']).to eq([29, 58])
      expect(saved['3']).to eq([59, 88])
      expect(saved['4']).to eq([89, 100])
    end

    it 'applies the last save when two admins save sequentially; both see the same final configuration',
        testID: %w[61813701 61813692] do
      second_admin = add_test_agent(@account, role: @account.roles.account_admin_role.id)
      admin_one_mapping = { 1 => [0, 30], 2 => [31, 50], 3 => [51, 75], 4 => [76, 100] }
      admin_two_mapping = { 1 => [0, 40], 2 => [41, 55], 3 => [56, 80], 4 => [81, 100] }

      login_as(@agent)
      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: admin_one_mapping)[:params],
          as: :json
      expect(response).to have_http_status(:ok)

      login_as(second_admin)
      get :risk_threshold, params: construct_params(id: @primary_ws.display_id)[:params]
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['change_risk_mapping']['1']).to eq([0, 30])

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: admin_two_mapping)[:params],
          as: :json
      expect(response).to have_http_status(:ok)
      final = JSON.parse(response.body)['change_risk_mapping']
      expect(final['1']).to eq([0, 40])
      expect(final['2']).to eq([41, 55])
      expect(final['3']).to eq([56, 80])
      expect(final['4']).to eq([81, 100])

      login_as(@agent)
      get :risk_threshold, params: construct_params(id: @primary_ws.display_id)[:params]
      expect(response).to have_http_status(:ok)
      reloaded = JSON.parse(response.body)['change_risk_mapping']
      expect(reloaded['1']).to eq([0, 40])
      expect(reloaded['2']).to eq([41, 55])
      expect(reloaded['3']).to eq([56, 80])
      expect(reloaded['4']).to eq([81, 100])

      login_as(second_admin)
      get :risk_threshold, params: construct_params(id: @primary_ws.display_id)[:params]
      expect(response).to have_http_status(:ok)
      other = JSON.parse(response.body)['change_risk_mapping']
      expect(other['1']).to eq(reloaded['1'])
      expect(other['2']).to eq(reloaded['2'])
      expect(other['3']).to eq(reloaded['3'])
      expect(other['4']).to eq(reloaded['4'])
    end

    it 'allows editing a previously saved risk threshold configuration', testID: '61813662' do
      set_risk_mapping(@primary_ws, default_risk_mapping)

      updated = { 1 => [0, 35], 2 => [36, 60], 3 => [61, 80], 4 => [81, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: updated)[:params],
          as: :json

      expect(response).to have_http_status(:ok)
      saved = JSON.parse(response.body)['change_risk_mapping']
      expect(saved['1']).to eq([0, 35])
      expect(saved['2']).to eq([36, 60])
      expect(saved['3']).to eq([61, 80])
      expect(saved['4']).to eq([81, 100])
    end

    it 'response contains all four risk level keys spanning 0 to 100', testID: '61813684' do
      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id,
                                    change_risk_mapping: default_risk_mapping)[:params],
          as: :json

      expect(response).to have_http_status(:ok)
      saved = JSON.parse(response.body)['change_risk_mapping']
      expect(saved).to include('1', '2', '3', '4')
      expect(saved['1'][0]).to eq(0)
      expect(saved['4'][1]).to eq(100)
    end

    it 'accepts smallest valid Low range: Low:0-1, Medium:2-3, High:4-5, VH:6-100',
        testID: '61813676' do
      mapping = { 1 => [0, 1], 2 => [2, 3], 3 => [4, 5], 4 => [6, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:ok)
      saved = JSON.parse(response.body)['change_risk_mapping']
      expect(saved['1']).to eq([0, 1])
      expect(saved['4']).to eq([6, 100])
    end

    it 'accepts smallest valid Very High range: High:51-98, VH:99-100',
        testID: '61813677' do
      mapping = { 1 => [0, 25], 2 => [26, 50], 3 => [51, 98], 4 => [99, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:ok)
      saved = JSON.parse(response.body)['change_risk_mapping']
      expect(saved['3']).to eq([51, 98])
      expect(saved['4']).to eq([99, 100])
    end

    it 'accepts consecutive minimal ranges for all levels: Low:0-1, Medium:2-3, High:4-5, VH:6-100',
        testID: '61813678' do
      mapping = { 1 => [0, 1], 2 => [2, 3], 3 => [4, 5], 4 => [6, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:ok)
      saved = JSON.parse(response.body)['change_risk_mapping']
      expect(saved['1']).to eq([0, 1])
      expect(saved['2']).to eq([2, 3])
      expect(saved['3']).to eq([4, 5])
      expect(saved['4']).to eq([6, 100])
    end

    it 'returns 422 when end points are not in ascending order',
        testID: '61813668' do
      mapping = { 1 => [0, 50], 2 => [40, 30], 3 => [31, 80], 4 => [81, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors']).to be_present
    end

    it 'returns bad_request when bands have non-ascending endpoints (reversed min/max, e.g. 20–0, 80–70, 60–30)',
        testID: '61813685' do
      mapping = {
        1 => [20, 0],
        2 => [80, 70],
        3 => [60, 30],
        4 => [31, 100]
      }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:bad_request)
      errors = JSON.parse(response.body)['errors']
      expect(errors).to be_present
      expect(errors.first['field']).to eq('change_risk_mapping')
      expect(errors.first['message']).to be_present
    end

    it 'returns 422 when a threshold value is outside the 0-100 range',
        testID: '61813669' do
      mapping = { 1 => [0, 25], 2 => [26, 50], 3 => [51, 75], 4 => [76, 105] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:bad_request)
      errors = JSON.parse(response.body)['errors']
      expect(errors).to be_present
      expect(errors.first['message']).to be_present
    end

    it 'returns 422 when end points contain repeated values (Low end == Medium end)',
        testID: '61813670' do
      mapping = { 1 => [0, 40], 2 => [41, 40], 3 => [41, 80], 4 => [81, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors']).to be_present
    end

    it 'returns 422 when ranges are overlapping', testID: '61813671' do
      mapping = { 1 => [0, 50], 2 => [40, 60], 3 => [61, 80], 4 => [81, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors']).to be_present
    end

    it 'returns 422 when a range has start >= end (empty range)', testID: '61813672' do
      mapping = { 1 => [0, 25], 2 => [26, 25], 3 => [26, 75], 4 => [76, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors']).to be_present
    end

    it 'returns 422 when non-numeric (string) values are provided as end points',
        testID: '61813674' do
      mapping = { 1 => [0, 'abc'], 2 => [26, 50], 3 => [51, 75], 4 => [76, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:bad_request)
      errors = JSON.parse(response.body)['errors']
      expect(errors).to be_present
      expect(errors.first['field']).to eq('change_risk_mapping')
    end

    it 'returns 422 when decimal (float) values are provided as end points',
        testID: '61813675' do
      mapping = { 1 => [0, 25.5], 2 => [26, 50], 3 => [51, 75], 4 => [76, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:bad_request)
      errors = JSON.parse(response.body)['errors']
      expect(errors).to be_present
      expect(errors.first['field']).to eq('change_risk_mapping')
    end

    it 'returns 422 when Low end equals or exceeds Medium end point',
        testID: '61813679' do
      mapping = { 1 => [0, 50], 2 => [51, 50], 3 => [51, 80], 4 => [81, 100] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors']).to be_present
    end

    it 'error response contains field, message and code for invalid configuration',
        testID: '61813686' do
      mapping = { 1 => [0, 25], 2 => [26, 50], 3 => [51, 75], 4 => [76, 110] }

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id, change_risk_mapping: mapping)[:params],
          as: :json

      expect(response).to have_http_status(:bad_request)
      errors = JSON.parse(response.body)['errors']
      expect(errors).to be_an(Array).and be_present
      expect(errors.first).to include('field', 'message', 'code')
      expect(errors.first['field']).to eq('change_risk_mapping')
      expect(errors.first['message']).to be_present
    end

    it 'returns 403 when a user without edit_change_risk_level attempts to update',
       testID: '61813697' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)

      put :update_risk_threshold,
          params: construct_params(id: @primary_ws.display_id,
                                   change_risk_mapping: default_risk_mapping)[:params],
          as: :json

      expect(response).to have_http_status(:forbidden)
    end

    context 'when the workspace update fails' do
      it 'renders custom errors when preferences cannot be persisted' do
        valid_mapping = default_risk_mapping

        allow_any_instance_of(Workspace).to receive(:update).and_wrap_original do |_method, *_args|
          _method.receiver.errors.add(:preferences, 'update failed')
          false
        end

        put :update_risk_threshold,
            params: construct_params(id: @primary_ws.display_id,
                                     change_risk_mapping: valid_mapping)[:params],
            as: :json

        expect(response).to have_http_status(:bad_request)
        errors = JSON.parse(response.body)['errors']
        expect(errors).to be_present
      end
    end
  end

  describe 'load_visible_include_global_object - workspace not found' do
    let(:non_existent_id) { 999_999 }

    it 'returns 404 when GET risk_threshold is called with a non-existent workspace id' do
      get :risk_threshold, params: construct_params(id: non_existent_id)[:params]

      expect(response).to have_http_status(:not_found)
    end

    it 'returns 404 when PUT update_risk_threshold is called with a non-existent workspace id' do
      put :update_risk_threshold,
          params: construct_params(id: non_existent_id,
                                   change_risk_mapping: default_risk_mapping)[:params],
          as: :json

      expect(response).to have_http_status(:not_found)
    end
  end
end
