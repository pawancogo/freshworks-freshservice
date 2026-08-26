# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Covers trial-account portal cap (3 total including default) and paid upgrade behavior.
# Related manual cases: TC-61823907, TC-61823908, TC-61823910, TC-61823912, TC-61823913, TC-61823915
#
# Uses PortalApiHelpers only (same patterns as portals_spec.rb: list/create/delete/clone + portal_payload).
#
# Existing overlap:
# - TC-61801268 in portals_spec.rb: non-trial limit via max_workspaces_limit (create + clone).
# - spec/lib/portal/portals_validation_methods_spec.rb: unit coverage for trial cap (3) vs workspace limit.
RSpec.describe 'API Portals — trial account portal limit', type: :request do
  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json'
    }
  end
  let(:trial_limit) { Portal::Constants::TRIAL_ACCOUNT_MAX_PORTALS }
  let(:limit_error_fragment) { "You've reached the maximum limit of #{trial_limit} portals" }

  before_all do
    make_account_current do
      setup_multiple_portals_account
    end
  end

  before do
    setup_portal_assumptions
  end

  context 'when subscription is trial (stubbed)' do
    before do
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      JSON.parse(response.body)['portals'].reject { |p| p['main_portal'] }.each do |p|
        delete_portal_via_api(portal_id: p['id'], headers: headers)
        expect(response).to have_http_status(:no_content)
      end
    end

    after do
      list_portals_via_api(headers: headers)
      if response.successful?
        JSON.parse(response.body)['portals'].reject { |p| p['main_portal'] }.each do |p|
          delete_portal_via_api(portal_id: p['id'], headers: headers)
        end
      end
    end

    it 'allows three portals total including the default (default counts toward cap)',
       testID: %w(61823907 61823910) do
      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['portals'].size).to eq(1)

      (trial_limit - 1).times do |i|
        payload = portal_payload_for_all_workspaces(
          portal_name: "Trial cap fill #{i} #{SecureRandom.hex(4)}",
          portal_url: "#{SecureRandom.hex(4)}.example.com"
        )
        create_portal_via_api(headers: headers, payload: payload)
        expect(response).to have_http_status(:created)
        verify_portal_response(JSON.parse(response.body), expected_name: payload.dig(:portal, :name))
      end

      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['portals'].size).to eq(trial_limit)
    end

    it 'rejects creating a fourth portal with bad_request', testID: %w(61823908) do
      (trial_limit - 1).times do |i|
        payload = portal_payload_for_all_workspaces(
          portal_name: "Trial cap fill #{i} #{SecureRandom.hex(4)}",
          portal_url: "#{SecureRandom.hex(4)}.example.com"
        )
        create_portal_via_api(headers: headers, payload: payload)
        expect(response).to have_http_status(:created)
      end

      overflow_payload = portal_payload_for_all_workspaces(
        portal_name: "Trial overflow #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: overflow_payload)
      expect(response).to have_http_status(:bad_request)
      err = JSON.parse(response.body).dig('errors', 0)
      expect(err['code']).to eq('invalid_value')
      expect(err['message']).to include(limit_error_fragment)
    end

    it 'rejects clone when the trial portal cap is reached', testID: %w(61823908) do
      (trial_limit - 1).times do |i|
        payload = portal_payload_for_all_workspaces(
          portal_name: "Trial cap fill #{i} #{SecureRandom.hex(4)}",
          portal_url: "#{SecureRandom.hex(4)}.example.com"
        )
        create_portal_via_api(headers: headers, payload: payload)
        expect(response).to have_http_status(:created)
      end

      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      portal_to_clone = JSON.parse(response.body)['portals'].first
      clone_portal_via_api(portal_id: portal_to_clone['id'], headers: headers)
      expect(response).to have_http_status(:bad_request)
      clone_err = JSON.parse(response.body).dig('errors', 0)
      expect(clone_err['code']).to eq('invalid_value')
      expect(clone_err['message']).to include(limit_error_fragment)
    end

    it 'allows creating again after deleting a non-default portal below the cap', testID: %w(61823913) do
      (trial_limit - 1).times do |i|
        payload = portal_payload_for_all_workspaces(
          portal_name: "Trial cap fill #{i} #{SecureRandom.hex(4)}",
          portal_url: "#{SecureRandom.hex(4)}.example.com"
        )
        create_portal_via_api(headers: headers, payload: payload)
        expect(response).to have_http_status(:created)
      end

      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      non_main = JSON.parse(response.body)['portals'].reject { |p| p['main_portal'] }.first
      delete_portal_via_api(portal_id: non_main['id'], headers: headers)
      expect(response).to have_http_status(:no_content)

      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['portals'].size).to eq(trial_limit - 1)

      reopen = portal_payload_for_all_workspaces(
        portal_name: "After delete #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: reopen)
      expect(response).to have_http_status(:created)

      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['portals'].size).to eq(trial_limit)
    end
  end

  context 'when subscription is not trial (paid, stubbed)' do
    before do
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      JSON.parse(response.body)['portals'].reject { |p| p['main_portal'] }.each do |p|
        delete_portal_via_api(portal_id: p['id'], headers: headers)
        expect(response).to have_http_status(:no_content)
      end
      @previous_max_workspaces_limit = nil
      make_account_current do |current_account|
        settings = current_account.account_additional_settings
        @previous_max_workspaces_limit = settings.additional_settings[:max_workspaces_limit]
        settings.additional_settings[:max_workspaces_limit] = 25
        settings.save!
      end
    end

    after do
      list_portals_via_api(headers: headers)
      if response.successful?
        JSON.parse(response.body)['portals'].reject { |p| p['main_portal'] }.each do |p|
          delete_portal_via_api(portal_id: p['id'], headers: headers)
        end
      end
      make_account_current do |current_account|
        settings = current_account.account_additional_settings
        settings.additional_settings[:max_workspaces_limit] = @previous_max_workspaces_limit
        settings.save!
      end
    end

    it 'does not apply the three-portal trial cap (can create beyond three)', testID: %w(61823912) do
      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['portals'].size).to eq(1)

      3.times do |i|
        payload = portal_payload_for_all_workspaces(
          portal_name: "Paid extra #{i} #{SecureRandom.hex(4)}",
          portal_url: "#{SecureRandom.hex(4)}.example.com"
        )
        create_portal_via_api(headers: headers, payload: payload)
        expect(response).to have_http_status(:created)
      end

      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['portals'].size).to eq(4)
    end
  end

  context 'when trial account is upgraded to paid (stubbed)' do
    it 'allows a fourth portal after non-trial and workspace limit are applied', testID: %w(61823915) do
      previous_max = nil
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      JSON.parse(response.body)['portals'].reject { |p| p['main_portal'] }.each do |p|
        delete_portal_via_api(portal_id: p['id'], headers: headers)
        expect(response).to have_http_status(:no_content)
      end

      (trial_limit - 1).times do |i|
        payload = portal_payload_for_all_workspaces(
          portal_name: "Trial cap fill #{i} #{SecureRandom.hex(4)}",
          portal_url: "#{SecureRandom.hex(4)}.example.com"
        )
        create_portal_via_api(headers: headers, payload: payload)
        expect(response).to have_http_status(:created)
      end

      make_account_current do |current_account|
        settings = current_account.account_additional_settings
        previous_max = settings.additional_settings[:max_workspaces_limit]
        settings.additional_settings[:max_workspaces_limit] = 25
        settings.save!
      end

      allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)

      post_upgrade = portal_payload_for_all_workspaces(
        portal_name: "Post-upgrade #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: post_upgrade)
      expect(response).to have_http_status(:created)

      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['portals'].size).to eq(trial_limit + 1)
    ensure
      list_portals_via_api(headers: headers)
      if response.successful?
        JSON.parse(response.body)['portals'].reject { |p| p['main_portal'] }.each do |p|
          delete_portal_via_api(portal_id: p['id'], headers: headers)
        end
      end
      make_account_current do |current_account|
        settings = current_account.account_additional_settings
        settings.additional_settings[:max_workspaces_limit] = previous_max
        settings.save!
      end
    end
  end
end
