# frozen_string_literal: true

require 'spec_helper'
require Rails.root.to_s.concat('/spec/api/controllers/channel/iam/shared_examples/required_features.rb')

RSpec.describe Channel::Iam::JourneyServiceAuthenticator do
  include RolesHelper
  include GroupHelper
  describe '#construct_jrn_privilege' do
    it 'for agent with view_journeys' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_journey_requests])
      ws_info = {
        role: test_role.id,
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      user_permission = described_class.new(nil).safe_send('construct_jrn_privilege', agent)
      expect(user_permission).to(eql('16'))
    end
  end

  describe 'User#jrny_admin_privileges' do
    it 'returns non-zero bitmask for agent with journey privileges' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: Faker::Lorem.word, privilege_list: %w[view_journey_requests])
      ws_info = {
        role: test_role.id,
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      agent.make_current
      result = agent.jrny_admin_privileges
      expect(result).to be_a(String)
      expect(result.to_i).to be > 0
      expect(result.to_i & (2**4)).to eq(2**4)
    end

    it 'returns 0 for user with no journey privileges' do
      user = add_new_user(@account)
      user.make_current
      result = user.jrny_admin_privileges
      expect(result).to eq('0')
    end
  end

  describe '#payload' do
    it 'verify payload' do
      user = add_new_user(@account)
      user.make_current
      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15) )
      allow_any_instance_of(Account).to receive(:organisation).and_return(organisation)
      payload = described_class.new(nil).safe_send('payload')
      expect(payload[:user_id]).to(eq(user.id.to_s))
      expect(payload[:account_id]).to(eq(@account.id.to_s))
      expect(payload[:privileges]).to(eq('0'))
    end

    it 'verify payload for workspace privilages' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_journey_requests manage_tickets])
      ws_info = {
        role: test_role.id,
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      user.make_current
      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15) )
      allow_any_instance_of(Account).to receive(:organisation).and_return(organisation)
      payload = described_class.new(nil).safe_send('payload')
      expect(payload[:user][:ws_prv].second[:scps].first[:prv]).to(eql(%w[view_journey_requests]))
      expect(payload[:user][:ws_prv].second[:ws_id]).to(eql(primary_workspace.display_id))
      expect(payload[:user][:ws_prv].second[:scps].first[:id]).to(eql(User::SCOPE_MAPPING_BY_TOKEN_SYM[:entire_helpdesk]))
    end

    it 'verify payload contains res_grps in account with compressed restricted group ids' do
      primary_workspace = Workspace.primary_workspace
      non_restricted_group = create_group(@account, name: "NonRestricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: false)
      restricted_group1 = create_group(@account, name: "Restricted1_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)
      restricted_group2 = create_group(@account, name: "Restricted2_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

      user = add_new_user(@account)
      user.make_current

      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15))
      allow_any_instance_of(Account).to receive(:organisation).and_return(organisation)

      payload = described_class.new(nil).safe_send('payload')

      # res_grps should be a compressed Base64 string
      expect(payload[:account][:res_grps]).to be_a(String)

      # Decompress and verify contents
      decompressed = JSON.parse(Zlib::Inflate.inflate(Base64.strict_decode64(payload[:account][:res_grps])))
      expect(decompressed).to include(restricted_group1.id)
      expect(decompressed).to include(restricted_group2.id)
      expect(decompressed).not_to include(non_restricted_group.id)
    end
  end

  describe '#restricted_group_ids' do
    let(:authenticator) { described_class.new(nil) }
    let(:primary_workspace) { Workspace.primary_workspace }
    let(:organisation) { Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15)) }

    before do
      allow_any_instance_of(Account).to receive(:organisation).and_return(organisation)
      # Clear cache before each test
      @account.clear_restricted_group_ids_from_cache
    end

    it 'returns compressed Base64 encoded restricted group ids from cache' do
      restricted_group1 = create_group(@account, name: "RestrictedGroup1_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)
      restricted_group2 = create_group(@account, name: "RestrictedGroup2_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

      result = authenticator.send(:restricted_group_ids)

      expect(result).to be_a(String)

      # Decompress and verify
      decompressed = JSON.parse(Zlib::Inflate.inflate(Base64.strict_decode64(result)))
      expect(decompressed).to include(restricted_group1.id)
      expect(decompressed).to include(restricted_group2.id)
    end

    it 'excludes non-restricted groups from compressed result' do
      non_restricted_group = create_group(@account, name: "NonRestrictedGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: false)
      restricted_group = create_group(@account, name: "RestrictedGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

      result = authenticator.send(:restricted_group_ids)

      decompressed = JSON.parse(Zlib::Inflate.inflate(Base64.strict_decode64(result)))
      expect(decompressed).to include(restricted_group.id)
      expect(decompressed).not_to include(non_restricted_group.id)
    end

    it 'returns nil when no restricted groups exist' do
      create_group(@account, name: "NonRestrictedGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: false)

      # Clear cache to ensure fresh fetch with no restricted groups
      @account.clear_restricted_group_ids_from_cache

      result = authenticator.send(:restricted_group_ids)

      expect(result).to be_nil
    end

    it 'uses cached restricted group ids for subsequent calls' do
      restricted_group = create_group(@account, name: "RestrictedGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

      # First call populates cache
      result1 = authenticator.send(:restricted_group_ids)

      # Second call should return same result
      result2 = authenticator.send(:restricted_group_ids)

      expect(result1).to eq(result2)
      expect(result1).to be_a(String)

      # Verify both results contain the restricted group
      decompressed = JSON.parse(Zlib::Inflate.inflate(Base64.strict_decode64(result1)))
      expect(decompressed).to include(restricted_group.id)
    end
  end

  describe '#required_features' do
    include_examples 'required_features', nil, %i[journeys]
  end

  describe '#build headers' do
    it 'generates jwt for user' do
      user = add_new_user(@account)
      user.make_current
      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15) )
      allow_any_instance_of(Account).to receive(:organisation).and_return(organisation)
      headers = described_class.new(nil).build_headers
      expect(headers['authorization'].starts_with?('Bearer')).to(eq(true))
    end

    it 'loads the RSA key from file when not in test env' do
      allow(Rails.env).to receive(:test?).and_return(false)

      # Stub the file read to avoid needing a real PEM file
      pem = OpenSSL::PKey::RSA.new(2048).to_pem
      PEM_FILE_PATH = Rails.root.join('config/cert/journey-private.pem')
      expect(File).to receive(:read).with(PEM_FILE_PATH).and_return(pem)
      user = add_new_user(@account)
      user.make_current
      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15) )
      allow_any_instance_of(Account).to receive(:organisation).and_return(organisation)
      headers = described_class.new(nil).build_headers
      expect(headers['authorization'].starts_with?('Bearer')).to(eq(true))
    end
  end

  describe '#build_channel_headers' do
    let(:authenticator) { described_class.new(nil) }
    it 'returns the correct merged headers' do
      expected_headers_keys = %w[
        x-fwi-client-id
        accept
        X-Request-Id
        X-Forwarded-For
        x-fw-original-domain
        authorization
      ]
      user = add_new_user(@account)
      user.make_current
      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15) )
      allow_any_instance_of(Account).to receive(:organisation).and_return(organisation)

      # Call the private method using `send`
      result = authenticator.send(:build_channel_headers)
      expect(result.keys).to eq(expected_headers_keys)
    end

    it 'returns the correct merged headers without user' do
      expected_headers_keys = %w[
        x-fwi-client-id
        accept
        X-Request-Id
        X-Forwarded-For
        x-fw-original-domain
        authorization
      ]

      User.reset_current
      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15))
      allow_any_instance_of(Account).to receive(:organisation).and_return(organisation)

      result = authenticator.send(:build_channel_headers)
      expect(result.keys).to eq(expected_headers_keys)
    end

  end

  describe '#guest_api?' do
    it 'returns true for guest API path' do
      authenticator = described_class.new('/support/v1/guests')
      expect(authenticator.guest_api?).to be true
    end

    it 'returns false for non-guest API path' do
      authenticator = described_class.new('/api/v2/pm/some_path')
      expect(authenticator.guest_api?).to be false
    end
  end

  describe '#portal_scoped_workspace_ids' do
    let(:support_path) { '/support/v1/journeys/requests' }
    let(:authenticator) { described_class.new(support_path) }
    let(:portal_ws_ids) { [10, 20, 30] }
    let(:portal) { instance_double(Portal, portal_scoped_workspace_display_ids: portal_ws_ids) }

    before do
      @account.make_current
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with(:default_portal).and_return(portal)
    end

    it 'returns nil when path is nil (not a support portal request)' do
      auth = described_class.new(nil)
      expect(auth.send(:portal_scoped_workspace_ids, add_new_user(@account))).to be_nil
    end

    it 'returns nil when path is not under /support/' do
      auth = described_class.new('/api/v2/tickets')
      expect(auth.send(:portal_scoped_workspace_ids, add_new_user(@account))).to be_nil
    end

    it 'returns nil when account does not use esm multiple portals ITSM' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
      expect(authenticator.send(:portal_scoped_workspace_ids, add_new_user(@account))).to be_nil
    end

    it 'returns nil when default portal cannot be resolved' do
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with(:default_portal).and_return(nil)
      expect(authenticator.send(:portal_scoped_workspace_ids, add_new_user(@account))).to be_nil
    end

    it 'returns portal workspace ids when user is nil (treated as non-agent)' do
      expect(authenticator.send(:portal_scoped_workspace_ids, nil)).to eq(portal_ws_ids)
    end

    it 'returns portal workspace ids for a non-agent user regardless of workspace overlap' do
      requester = instance_double(User, workspace_ids: [10, 99], agent?: false)
      expect(authenticator.send(:portal_scoped_workspace_ids, requester)).to eq(portal_ws_ids)
    end

    it 'returns intersection of portal and agent workspace ids when agent shares workspaces' do
      agent = instance_double(User, workspace_ids: [10, 20, 99], agent?: true)
      expect(authenticator.send(:portal_scoped_workspace_ids, agent)).to eq([10, 20])
    end

    it 'returns nil when agent has no workspace overlap with portal-scoped ids' do
      agent = instance_double(User, workspace_ids: [1, 2, 3], agent?: true)
      expect(authenticator.send(:portal_scoped_workspace_ids, agent)).to be_nil
    end

    it 'uses empty workspace list when user omits workspace_ids' do
      requester = instance_double(User, workspace_ids: nil, agent?: false)
      expect(authenticator.send(:portal_scoped_workspace_ids, requester)).to eq(portal_ws_ids)
    end
  end

  describe '#needs_portal_from_request_host?' do
    before { @account.make_current }

    it 'returns true when esm multiple portals is on and path is under /support/' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      authenticator = described_class.new('/support/v1/journeys/requests')
      expect(authenticator.needs_portal_from_request_host?).to be true
    end

    it 'returns true for other support paths such as guests' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      authenticator = described_class.new('/support/v1/guests')
      expect(authenticator.needs_portal_from_request_host?).to be true
    end

    it 'returns false when esm multiple portals is off' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
      authenticator = described_class.new('/support/v1/foo')
      expect(authenticator.needs_portal_from_request_host?).to be false
    end

    it 'returns false when path is not support' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      authenticator = described_class.new('/api/v2/foo')
      expect(authenticator.needs_portal_from_request_host?).to be false
    end
  end
end
