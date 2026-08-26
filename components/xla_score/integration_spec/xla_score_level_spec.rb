# frozen_string_literal: true

require_relative '../../../spec/integration_spec_helper'

RSpec.describe 'API XLA score level', type: :request do
  include UsersHelper

  let(:xla_score_level_path) { '/api/_/xla-score-level' }

  let(:valid_xla_score_levels_default_partition) do
    {
      poor: { lower_bound: 0, upper_bound: 60 },
      average: { lower_bound: 61, upper_bound: 75 },
      good: { lower_bound: 76, upper_bound: 90 },
      excellent: { lower_bound: 91, upper_bound: 100 }
    }
  end

  before_all do
    account = make_account_current
    Workspace.primary_workspace&.make_current
    admin_role = account.roles.account_admin_role
    @admin_user = account.users.joins(:user_roles).where(user_roles: { role_id: admin_role.id }).first
    @admin_user ||= add_test_agent(account, role: admin_role.id)
    it_agent_role = account.roles.find_by!(name: Itil::RolesConstants::IT_AGENT_ROLE_NAME)
    @restricted_agent = add_test_agent(account, role: it_agent_role.id)
    @admin_user.make_current
  end

  let(:admin_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(@admin_user)
    }
  end

  before do
    allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(true)
  end

  describe 'GET /api/_/xla-score-level' do
    it 'returns four bands with lower and upper bounds', testID: 'TC-61813042' do
      get xla_score_level_path, headers: admin_headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')
      json = parsed_response
      levels = json['xla_score_levels']
      expect(levels.keys).to eq(%w[poor average good excellent])
      levels.each_value do |band|
        expect(band).to include('lower_bound', 'upper_bound')
        expect(band['lower_bound']).to be_a(Integer)
        expect(band['upper_bound']).to be_a(Integer)
      end
    end
  end

  describe 'PUT /api/_/xla-score-level' do
    it 'saves valid bands, returns payload with timestamps, GET returns persisted values', testID: 'TC-61813043, TC-61813044, TC-61813045, TC-61813046, TC-61813086, TC-61813088, TC-61813090' do
      body = { xla_score_levels: valid_xla_score_levels_default_partition }

      put xla_score_level_path, params: body.to_json, headers: admin_headers

      expect(response).to have_http_status(:ok)
      put_json = parsed_response
      expected_levels = valid_xla_score_levels_default_partition.deep_stringify_keys
      expect(put_json['xla_score_levels']).to eq(expected_levels)
      expect(put_json['created_at']).to be_present
      expect(put_json['updated_at']).to be_present

      get xla_score_level_path, headers: admin_headers

      expect(response).to have_http_status(:ok)
      get_json = parsed_response
      expect(get_json['xla_score_levels']).to eq(expected_levels)
    end

    it 'rejects overlapping ranges', testID: 'TC-61813049' do
      overlapping = {
        poor: { lower_bound: 0, upper_bound: 60 },
        average: { lower_bound: 55, upper_bound: 75 },
        good: { lower_bound: 76, upper_bound: 90 },
        excellent: { lower_bound: 91, upper_bound: 100 }
      }

      put xla_score_level_path, params: { xla_score_levels: overlapping }.to_json, headers: admin_headers

      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors']).to eq(['Xla score levels Score ranges cannot overlap between bands.'])
    end

    it 'rejects gaps in 0-100 coverage', testID: 'TC-61813050' do
      gapped = {
        poor: { lower_bound: 0, upper_bound: 60 },
        average: { lower_bound: 61, upper_bound: 75 },
        good: { lower_bound: 76, upper_bound: 90 },
        excellent: { lower_bound: 92, upper_bound: 100 }
      }

      put xla_score_level_path, params: { xla_score_levels: gapped }.to_json, headers: admin_headers

      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors']).to eq(['Xla score levels Score range must cover 0-100 without gaps.'])
    end

    it 'rejects non-integer bounds', testID: 'TC-61813051' do
      bad = valid_xla_score_levels_default_partition.merge(poor: { lower_bound: 'abc', upper_bound: 60 })

      put xla_score_level_path, params: { xla_score_levels: bad }.to_json, headers: admin_headers

      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors']).to eq(['Xla score levels Please enter valid numeric ranges for each band.'])
    end

    it 'rejects negative lower bound', testID: 'TC-61813052' do
      bad = valid_xla_score_levels_default_partition.merge(poor: { lower_bound: -10, upper_bound: 60 })

      put xla_score_level_path, params: { xla_score_levels: bad }.to_json, headers: admin_headers

      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors']).to eq(['Xla score levels Please enter valid numeric ranges for each band.'])
    end

    it 'rejects lower_bound greater than upper_bound', testID: 'TC-61813053' do
      bad = valid_xla_score_levels_default_partition.merge(excellent: { lower_bound: 100, upper_bound: 76 })

      put xla_score_level_path, params: { xla_score_levels: bad }.to_json, headers: admin_headers

      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors']).to eq(['Xla score levels Please enter valid numeric ranges for each band.'])
    end

    it 'rejects upper_bound above 100 and very large values', testID: 'TC-61813089, TC-61813096' do
      over = valid_xla_score_levels_default_partition.merge(excellent: { lower_bound: 91, upper_bound: 150 })
      put xla_score_level_path, params: { xla_score_levels: over }.to_json, headers: admin_headers
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors']).to eq(['Xla score levels Please enter valid numeric ranges for each band.'])

      huge = valid_xla_score_levels_default_partition.merge(average: { lower_bound: 61, upper_bound: 999_999 })
      put xla_score_level_path, params: { xla_score_levels: huge }.to_json, headers: admin_headers
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors']).to eq(['Xla score levels Please enter valid numeric ranges for each band.'])
    end

    it 'rejects invalid multi-band payload (TC-61813091)', testID: 'TC-61813091' do
      invalid = {
        poor: { lower_bound: 0, upper_bound: 23 },
        average: { lower_bound: -20, upper_bound: 52 },
        good: { lower_bound: 53, upper_bound: 53 },
        excellent: { lower_bound: 54, upper_bound: 100 }
      }

      put xla_score_level_path, params: { xla_score_levels: invalid }.to_json, headers: admin_headers

      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors']).to eq(['Xla score levels Please enter valid numeric ranges for each band.'])
    end

    it 'rejects special characters in bounds', testID: 'TC-61813095' do
      bad = valid_xla_score_levels_default_partition.merge(poor: { lower_bound: '@', upper_bound: 60 })

      put xla_score_level_path, params: { xla_score_levels: bad }.to_json, headers: admin_headers

      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors']).to eq(['Xla score levels Please enter valid numeric ranges for each band.'])
    end

    it 'rejects null upper_bound', testID: 'TC-61813097' do
      bad = {
        poor: { lower_bound: 0, upper_bound: 60 },
        average: { lower_bound: 61, upper_bound: 75 },
        good: { lower_bound: 76, upper_bound: 90 },
        excellent: { lower_bound: 91, upper_bound: nil }
      }

      put xla_score_level_path, params: { xla_score_levels: bad }.to_json, headers: admin_headers

      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors']).to eq(['Xla score levels Please enter valid numeric ranges for each band.'])
    end
  end

  describe 'helpdesk_actions (TC-61813071, TC-61813100)' do
    it 'denies GET and PUT without helpdesk_actions', testID: 'TC-61813071, TC-61813100' do
      # IT Agent may still get :helpdesk_actions via IAM; stub forces 403 for this request spec.
      restricted_id = @restricted_agent.id
      allow_any_instance_of(User).to receive(:privilege?).and_wrap_original do |original, priv, *args, **kwargs|
        user = original.receiver
        if user.is_a?(User) && user.id == restricted_id && priv == :helpdesk_actions
          false
        else
          original.call(priv, *args, **kwargs)
        end
      end

      restricted_headers = {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(@restricted_agent)
      }

      get xla_score_level_path, headers: restricted_headers
      expect(response).to have_http_status(:forbidden)

      put xla_score_level_path,
          params: { xla_score_levels: valid_xla_score_levels_default_partition }.to_json,
          headers: restricted_headers
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'itsm_ticket_xla_policy feature flag (TC-61813099)' do
    it 'returns 404 when XLA policy feature is off', testID: 'TC-61813099' do
      allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(false)

      get xla_score_level_path, headers: admin_headers
      expect(response).to have_http_status(:not_found)

      put xla_score_level_path,
          params: { xla_score_levels: valid_xla_score_levels_default_partition }.to_json,
          headers: admin_headers
      expect(response).to have_http_status(:not_found)
    end
  end
end
