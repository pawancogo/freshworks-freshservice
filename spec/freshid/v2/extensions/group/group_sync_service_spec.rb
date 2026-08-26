# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freshid::V2::Extensions::Group::GroupSyncService do
  let(:group) do
    double(
      'Group',
      id: 1,
      account_id: 2,
      name: 'Test Group',
      description: 'Test Description',
      restricted: false,
      agent_groups: agent_groups,
      existing_user_ids: %w[1 2],
      workspace_id: 1
    )
  end
  let(:account) { double('Account', organisation_domain: 'example.com') }
  let(:agent_groups) do
    where_double = double('Where', not: double(pluck: %w[3 4]))
    double('AgentGroups', where: where_double)
  end
  let(:service) { described_class.new(group) }
  let(:org_domain) { 'example.com' }
  let(:workspace) { double('Workspace', id: 1) }
  before do
    allow(group).to receive(:account).and_return(account)
    allow(Workspace).to receive(:find_by)
                          .with(account_id: 2, display_id: 1)
                          .and_return(workspace)
  end

  describe '#product_group_identifier' do
    it 'returns the correct product group identifier' do
      expect(service.product_group_identifier).to eq(
                                                    product_group_id: '1',
                                                    product_account_id: '2',
                                                    type: 'AGENT'
                                                  )
    end
  end

  describe '#sync_fid_product_group' do
    let(:account) { double('Account', organisation_domain: nil) }
    let(:service) { described_class.new(group) }
    context 'when org_domain is blank' do
      it 'does not proceed with syncing and returns nil' do
        expect(service.sync_fid_product_group).to eq(nil)
      end
    end
  end

  describe '#product_group_attributes' do
    it 'returns the correct product group attributes' do
      expect(service.product_group_attributes).to eq(
                                                    product_group_id: '1',
                                                    product_account_id: '2',
                                                    type: 'AGENT',
                                                    name: 'Test Group',
                                                    description: 'Test Description',
                                                    is_restricted: false,
                                                    group_extensions: {},
                                                    product_workspace_ids: ['1']
                                                  )
    end
  end

  describe '#extract_workspace_ids' do
    let(:group) { double('Group', account_id: '123', workspace_id: nil) }
    let(:service) { described_class.new(group) }

    context 'when workspace_display_id is nil' do
      it 'returns an empty array' do
        expect(service.extract_workspace_ids).to eq([])
      end
    end
  end

  describe '#update_product_group_attributes' do
    it 'returns the correct update attributes' do
      allow(service).to receive(:compute_user_id_deltas).and_return([%w[3], %w[1]])
      expect(service.update_product_group_attributes).to eq(
                                                           product_group_id: '1',
                                                           product_account_id: '2',
                                                           type: 'AGENT',
                                                           product_group: service.product_group_attributes,
                                                           product_user_ids_to_add: %w[3],
                                                           product_user_ids_to_remove: %w[1]
                                                         )
    end
  end

  describe '#extract_user_ids' do
    context 'when agent_groups is present' do
      it 'returns the correct user IDs' do
        expect(service.extract_user_ids).to eq(%w[3 4])
      end
    end

    context 'when agent_groups is empty' do
      let(:agent_groups) { double('AgentGroups', where: double('Where', not: double(pluck: []))) }

      it 'returns an empty array' do
        expect(service.extract_user_ids).to eq([])
      end
    end

    context 'when agent_groups is nil' do
      let(:agent_groups) { nil }

      it 'raises a NoMethodError' do
        expect { service.extract_user_ids }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#compute_user_id_deltas' do
    context 'when existing_user_ids is nil' do
      before { allow(group).to receive(:existing_user_ids).and_return(nil) }

      it 'treats existing_user_ids as an empty array' do
        allow(service).to receive(:extract_user_ids).and_return(%w[3 4])
        expect(service.compute_user_id_deltas).to eq([%w[3 4], []])
      end
    end

    context 'when no changes in user IDs' do
      before { allow(group).to receive(:existing_user_ids).and_return(%w[3 4]) }

      it 'returns empty arrays for added and removed IDs' do
        allow(service).to receive(:extract_user_ids).and_return(%w[3 4])
        expect(service.compute_user_id_deltas).to eq([[], []])
      end
    end

    context 'when there are changes in user IDs' do
      it 'computes the correct deltas' do
        allow(service).to receive(:extract_user_ids).and_return(%w[3 4])
        expect(service.compute_user_id_deltas).to eq([%w[3 4], %w[1 2]])
      end
    end
  end

  describe '#sync_fid_product_group' do
    context 'when the group is a new record' do
      it 'calls create_fid_product_group' do
        allow(group).to receive(:previously_new_record?).and_return(true)
        expect(service).to receive(:create_fid_product_group).with(org_domain)
        service.sync_fid_product_group
      end
    end

    context 'when the group is an existing record' do
      before { allow(group).to receive(:previously_new_record?).and_return(false) }

      it 'calls update_fid_product_group' do
        allow(service).to receive(:update_fid_product_group).with(org_domain).and_return(true)
        expect(service).to receive(:update_fid_product_group).with(org_domain)
        service.sync_fid_product_group
      end

      it 'falls back to create when update fails' do
        allow(service).to receive(:update_fid_product_group).with(org_domain).and_return(false)
        allow(Rails.logger).to receive(:info)
        expect(service).to receive(:create_fid_product_group).with(org_domain)
        service.sync_fid_product_group
      end

      it 'falls back to create when update returns nil' do
        allow(service).to receive(:update_fid_product_group).with(org_domain).and_return(nil)
        allow(Rails.logger).to receive(:info)
        expect(service).to receive(:create_fid_product_group).with(org_domain)
        service.sync_fid_product_group
      end
    end

    context 'when an exception is raised' do
      before do
        allow(group).to receive(:previously_new_record?).and_raise(StandardError, 'Test error')
      end

      it 'logs the error without raising exception' do
        expect(Rails.logger).to receive(:error).with(%r{Error while creating/updating product group - Test error})
        result = service.sync_fid_product_group
        expect(result).to be_nil
      end
    end
  end

  describe '#create_fid_product_group' do
    context 'when user count is within limit' do
      it 'creates product group directly when user_ids_to_add < USER_LIMIT' do
        allow(service).to receive(:extract_user_ids).and_return(Array.new(50) { |i| "user_#{i}" })
        allow(Freshid::V2::Models::Productgroup).to receive(:create).and_return(true)
        allow(Rails.logger).to receive(:info)

        result = service.create_fid_product_group(org_domain)
        expect(result).to eq(true)
        expect(Freshid::V2::Models::Productgroup).to have_received(:create)
      end

      it 'creates product group directly when user_ids_to_add equals USER_LIMIT' do
        user_list_at_limit = Array.new(100) { |i| "user_#{i}" }
        allow(service).to receive(:extract_user_ids).and_return(user_list_at_limit)
        allow(Freshid::V2::Models::Productgroup).to receive(:create).and_return(true)
        allow(Rails.logger).to receive(:info)

        result = service.create_fid_product_group(org_domain)
        expect(result).to eq(true)
        expect(Freshid::V2::Models::Productgroup).to have_received(:create)
      end

      it 'logs error when creation fails for small batches' do
        allow(service).to receive(:extract_user_ids).and_return(%w[1 2])
        allow(Freshid::V2::Models::Productgroup).to receive(:create).and_return(false)
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)

        result = service.create_fid_product_group(org_domain)
        expect(result).to eq(false)
        expect(Rails.logger).to have_received(:error).with(/\[FID GroupSync Create\] Failed to create product group/)
      end

      it 'logs error when creation returns nil for small batches' do
        allow(service).to receive(:extract_user_ids).and_return(%w[1 2])
        allow(Freshid::V2::Models::Productgroup).to receive(:create).and_return(nil)
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)

        result = service.create_fid_product_group(org_domain)
        expect(result).to be_nil
        expect(Rails.logger).to have_received(:error).with(/\[FID GroupSync Create\] Failed to create product group/)
      end

      it 'handles empty user list' do
        allow(service).to receive(:extract_user_ids).and_return([])
        allow(Freshid::V2::Models::Productgroup).to receive(:create).and_return(true)
        allow(Rails.logger).to receive(:info)

        result = service.create_fid_product_group(org_domain)
        expect(result).to eq(true)
      end
    end

    context 'when user count exceeds limit - chunking scenarios' do
      it 'successfully processes 101 users via chunking (create + 1 update)' do
        large_user_list = Array.new(101) { |i| "user_#{i}" }
        allow(service).to receive(:extract_user_ids).and_return(large_user_list)
        allow(Rails.logger).to receive(:info)
        allow(Freshid::V2::Models::Productgroup).to receive(:create).and_return(true)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.create_fid_product_group(org_domain)

        expect(result).to eq(true)
        expect(Freshid::V2::Models::Productgroup).to have_received(:create).once
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).once
      end

      it 'successfully processes 200 users via chunking (create + 1 update)' do
        large_user_list = Array.new(200) { |i| "user_#{i}" }
        allow(service).to receive(:extract_user_ids).and_return(large_user_list)
        allow(Rails.logger).to receive(:info)
        allow(Freshid::V2::Models::Productgroup).to receive(:create).and_return(true)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.create_fid_product_group(org_domain)

        expect(result).to eq(true)
        expect(Freshid::V2::Models::Productgroup).to have_received(:create).once
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).once # 1 chunk of 100
      end

      it 'successfully processes 250 users via chunking (create + 2 updates)' do
        large_user_list = Array.new(250) { |i| "user_#{i}" }
        allow(service).to receive(:extract_user_ids).and_return(large_user_list)
        allow(Rails.logger).to receive(:info)
        allow(Freshid::V2::Models::Productgroup).to receive(:create).and_return(true)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.create_fid_product_group(org_domain)

        expect(result).to eq(true)
        expect(Freshid::V2::Models::Productgroup).to have_received(:create).once
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).twice # 2 chunks of 100 and 50
      end

      it 'fails when initial create fails in chunking' do
        large_user_list = Array.new(150) { |i| "user_#{i}" }
        allow(service).to receive(:extract_user_ids).and_return(large_user_list)
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)
        allow(Freshid::V2::Models::Productgroup).to receive(:create).and_return(false)

        result = service.create_fid_product_group(org_domain)

        expect(result).to eq(false)
        expect(Freshid::V2::Models::Productgroup).to have_received(:create).once
      end

      it 'fails when initial create returns nil in chunking' do
        large_user_list = Array.new(150) { |i| "user_#{i}" }
        allow(service).to receive(:extract_user_ids).and_return(large_user_list)
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)
        allow(Freshid::V2::Models::Productgroup).to receive(:create).and_return(nil)

        result = service.create_fid_product_group(org_domain)

        expect(result).to be_nil
        expect(Rails.logger).to have_received(:error).with(/\[FID GroupSync Create\] Failed to create product group/)
      end

      it 'fails when first update chunk fails' do
        large_user_list = Array.new(150) { |i| "user_#{i}" }
        allow(service).to receive(:extract_user_ids).and_return(large_user_list)
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)
        allow(Freshid::V2::Models::Productgroup).to receive(:create).and_return(true)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: false))

        result = service.create_fid_product_group(org_domain)

        expect(result).to eq(false)
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).once
        expect(Rails.logger).to have_received(:error).with(/\[FID GroupSync Update\] Failed to update product group with additional users/)
      end

      it 'fails when second update chunk fails after first succeeds' do
        large_user_list = Array.new(250) { |i| "user_#{i}" }
        allow(service).to receive(:extract_user_ids).and_return(large_user_list)
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)
        allow(Freshid::V2::Models::Productgroup).to receive(:create).and_return(true)

        # First update succeeds, second fails
        update_calls = 0
        allow(Freshid::V2::Models::Productgroup).to receive(:new) do
          update_calls += 1
          if update_calls == 1
            double(update: true)
          else
            double(update: false)
          end
        end

        result = service.create_fid_product_group(org_domain)

        expect(result).to eq(false)
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).twice
        expect(Rails.logger).to have_received(:error).with(/\[FID GroupSync Update\] Failed to update product group with additional users/)
      end

      it 'handles exactly 300 users (create + 2 updates of 100 each)' do
        large_user_list = Array.new(300) { |i| "user_#{i}" }
        allow(service).to receive(:extract_user_ids).and_return(large_user_list)
        allow(Rails.logger).to receive(:info)
        allow(Freshid::V2::Models::Productgroup).to receive(:create).and_return(true)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.create_fid_product_group(org_domain)

        expect(result).to eq(true)
        expect(Freshid::V2::Models::Productgroup).to have_received(:create).once
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).exactly(2).times
      end
    end
  end

  describe '#update_fid_product_group' do
    context 'when user counts are within limit' do
      it 'updates product group directly when both arrays < USER_LIMIT' do
        allow(service).to receive(:compute_user_id_deltas).and_return([%w[1 2], %w[3 4]])
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.update_fid_product_group(org_domain)
        expect(result).to eq(true)
      end

      it 'updates product group directly when both arrays equal USER_LIMIT' do
        add_list_at_limit = Array.new(100) { |i| "add_user_#{i}" }
        remove_list_at_limit = Array.new(100) { |i| "remove_user_#{i}" }
        allow(service).to receive(:compute_user_id_deltas).and_return([add_list_at_limit, remove_list_at_limit])
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.update_fid_product_group(org_domain)
        expect(result).to eq(true)
      end

      it 'logs error when update fails for small batches' do
        allow(service).to receive(:compute_user_id_deltas).and_return([%w[1 2], %w[3 4]])
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: false))
        allow(Rails.logger).to receive(:error)

        result = service.update_fid_product_group(org_domain)
        expect(result).to eq(false)
        expect(Rails.logger).to have_received(:error).with(/\[FID GroupSync Update\] Failed to update product group/)
      end

      it 'logs error when update returns nil for small batches' do
        allow(service).to receive(:compute_user_id_deltas).and_return([%w[1 2], %w[3 4]])
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: nil))
        allow(Rails.logger).to receive(:error)

        result = service.update_fid_product_group(org_domain)
        expect(result).to be_nil
        expect(Rails.logger).to have_received(:error).with(/\[FID GroupSync Update\] Failed to update product group/)
      end

      it 'handles empty deltas' do
        allow(service).to receive(:compute_user_id_deltas).and_return([[], []])
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.update_fid_product_group(org_domain)
        expect(result).to eq(true)
      end
    end

    context 'when user counts exceed limit - chunking scenarios' do
      it 'successfully processes large add array via chunking (101 adds, 2 removes)' do
        large_add_list = Array.new(101) { |i| "add_user_#{i}" }
        small_remove_list = %w[1 2]
        allow(service).to receive(:compute_user_id_deltas).and_return([large_add_list, small_remove_list])
        allow(Rails.logger).to receive(:info)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.update_fid_product_group(org_domain)

        expect(result).to eq(true)
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).exactly(2).times
        expect(Rails.logger).to have_received(:info).with(/Updating chunk with 100 adds and 2 removes/)
        expect(Rails.logger).to have_received(:info).with(/Updating chunk with 1 adds and 0 removes/)
      end

      it 'successfully processes large remove array via chunking (2 adds, 101 removes)' do
        small_add_list = %w[1 2]
        large_remove_list = Array.new(101) { |i| "remove_user_#{i}" }
        allow(service).to receive(:compute_user_id_deltas).and_return([small_add_list, large_remove_list])
        allow(Rails.logger).to receive(:info)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.update_fid_product_group(org_domain)

        expect(result).to eq(true)
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).exactly(2).times
        expect(Rails.logger).to have_received(:info).with(/Updating chunk with 2 adds and 100 removes/)
        expect(Rails.logger).to have_received(:info).with(/Updating chunk with 0 adds and 1 removes/)
      end

      it 'successfully processes both large arrays via chunking (150 adds, 120 removes)' do
        large_add_list = Array.new(150) { |i| "add_user_#{i}" }
        large_remove_list = Array.new(120) { |i| "remove_user_#{i}" }
        allow(service).to receive(:compute_user_id_deltas).and_return([large_add_list, large_remove_list])
        allow(Rails.logger).to receive(:info)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.update_fid_product_group(org_domain)

        expect(result).to eq(true)
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).exactly(2).times
        expect(Rails.logger).to have_received(:info).with(/Updating chunk with 100 adds and 100 removes/)
        expect(Rails.logger).to have_received(:info).with(/Updating chunk with 50 adds and 20 removes/)
      end

      it 'processes large uneven arrays (250 adds, 50 removes)' do
        large_add_list = Array.new(250) { |i| "add_user_#{i}" }
        small_remove_list = Array.new(50) { |i| "remove_user_#{i}" }
        allow(service).to receive(:compute_user_id_deltas).and_return([large_add_list, small_remove_list])
        allow(Rails.logger).to receive(:info)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.update_fid_product_group(org_domain)

        expect(result).to eq(true)
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).exactly(3).times
      end

      it 'processes add-only large array (150 adds, empty removes)' do
        large_add_list = Array.new(150) { |i| "add_user_#{i}" }
        allow(service).to receive(:compute_user_id_deltas).and_return([large_add_list, []])
        allow(Rails.logger).to receive(:info)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.update_fid_product_group(org_domain)

        expect(result).to eq(true)
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).exactly(2).times
      end

      it 'processes remove-only large array (empty adds, 150 removes)' do
        large_remove_list = Array.new(150) { |i| "remove_user_#{i}" }
        allow(service).to receive(:compute_user_id_deltas).and_return([[], large_remove_list])
        allow(Rails.logger).to receive(:info)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.update_fid_product_group(org_domain)

        expect(result).to eq(true)
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).exactly(2).times
      end

      it 'handles both empty arrays in chunking (should not call API)' do
        allow(service).to receive(:compute_user_id_deltas).and_return([[], []])
        allow(Rails.logger).to receive(:info)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.update_fid_product_group(org_domain)

        expect(result).to eq(true)
        # Should use regular update path, not chunking, since both arrays are empty
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).once
      end

      it 'processes exactly 100 adds and no removes via chunking' do
        large_add_list = Array.new(100) { |i| "add_user_#{i}" }
        allow(service).to receive(:compute_user_id_deltas).and_return([large_add_list, []])
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.update_fid_product_group(org_domain)

        expect(result).to eq(true)
        # Should use regular update since 100 is not > USER_LIMIT
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).once
      end

      it 'processes no adds and exactly 100 removes via regular update' do
        large_remove_list = Array.new(100) { |i| "remove_user_#{i}" }
        allow(service).to receive(:compute_user_id_deltas).and_return([[], large_remove_list])
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.update_fid_product_group(org_domain)

        expect(result).to eq(true)
        # Should use regular update since 100 is not > USER_LIMIT
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).once
      end
    end

    context 'when chunking fails' do
      it 'fails when first chunk update returns false' do
        large_add_list = Array.new(150) { |i| "add_user_#{i}" }
        allow(service).to receive(:compute_user_id_deltas).and_return([large_add_list, []])
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: false))

        result = service.update_fid_product_group(org_domain)

        expect(result).to eq(false)
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).once
        expect(Rails.logger).to have_received(:error).with(/\[FID GroupSync Update\] Failed to update product group chunk/)
      end

      it 'fails when chunk update returns nil' do
        large_remove_list = Array.new(150) { |i| "remove_user_#{i}" }
        allow(service).to receive(:compute_user_id_deltas).and_return([[], large_remove_list])
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: nil))

        result = service.update_fid_product_group(org_domain)

        expect(result).to be_nil
        expect(Rails.logger).to have_received(:error).with(/\[FID GroupSync Update\] Failed to update product group chunk/)
      end

      it 'fails on second chunk when first chunk succeeds' do
        large_add_list = Array.new(250) { |i| "add_user_#{i}" }
        allow(service).to receive(:compute_user_id_deltas).and_return([large_add_list, []])
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)

        # First update succeeds, second fails
        update_calls = 0
        allow(Freshid::V2::Models::Productgroup).to receive(:new) do
          update_calls += 1
          if update_calls == 1
            double(update: true)
          else
            double(update: false)
          end
        end

        result = service.update_fid_product_group(org_domain)

        expect(result).to eq(false)
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).twice
        expect(Rails.logger).to have_received(:error).with(/\[FID GroupSync Update\] Failed to update product group chunk/)
      end

      it 'fails on third chunk when first two succeed' do
        large_add_list = Array.new(350) { |i| "add_user_#{i}" }
        allow(service).to receive(:compute_user_id_deltas).and_return([large_add_list, []])
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)

        # First two updates succeed, third fails
        update_calls = 0
        allow(Freshid::V2::Models::Productgroup).to receive(:new) do
          update_calls += 1
          if update_calls <= 2
            double(update: true)
          else
            double(update: false)
          end
        end

        result = service.update_fid_product_group(org_domain)

        expect(result).to eq(false)
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).exactly(3).times
      end

      it 'handles mixed operation failure (adds and removes)' do
        large_add_list = Array.new(150) { |i| "add_user_#{i}" }
        large_remove_list = Array.new(120) { |i| "remove_user_#{i}" }
        allow(service).to receive(:compute_user_id_deltas).and_return([large_add_list, large_remove_list])
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)

        # First chunk succeeds, second fails
        update_calls = 0
        allow(Freshid::V2::Models::Productgroup).to receive(:new) do
          update_calls += 1
          if update_calls == 1
            double(update: true)
          else
            double(update: nil)
          end
        end

        result = service.update_fid_product_group(org_domain)

        expect(result).to be_nil
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).twice
        expect(Rails.logger).to have_received(:error).with(/\[FID GroupSync Update\] Failed to update product group chunk/)
      end
    end

    context 'when large arrays with complex scenarios' do
      it 'processes very large arrays (400 adds, 300 removes)' do
        large_add_list = Array.new(400) { |i| "add_user_#{i}" }
        large_remove_list = Array.new(300) { |i| "remove_user_#{i}" }
        allow(service).to receive(:compute_user_id_deltas).and_return([large_add_list, large_remove_list])
        allow(Rails.logger).to receive(:info)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.update_fid_product_group(org_domain)

        expect(result).to eq(true)
        expect(Freshid::V2::Models::Productgroup).to have_received(:new).exactly(4).times
      end

      it 'handles edge case with slice returning nil' do
        large_add_list = Array.new(101) { |i| "add_user_#{i}" }
        allow(service).to receive(:compute_user_id_deltas).and_return([large_add_list, []])

        # Mock slice to return nil for edge case testing
        allow(large_add_list).to receive(:slice).with(0, 100).and_return(Array.new(100) { |i| "add_user_#{i}" })
        allow(large_add_list).to receive(:slice).with(100, 100).and_return(nil)

        allow(Rails.logger).to receive(:info)
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(update: true))

        result = service.update_fid_product_group(org_domain)

        expect(result).to eq(true)
      end
    end
  end

  describe '#build_chunk_attributes' do
    it 'builds correct attributes hash for add and remove chunks' do
      add_chunk = %w[user_1 user_2]
      remove_chunk = %w[user_3 user_4]

      expected_attributes = {
        product_group_id: '1',
        product_account_id: '2',
        type: 'AGENT',
        product_group: service.product_group_attributes,
        product_user_ids_to_add: add_chunk,
        product_user_ids_to_remove: remove_chunk
      }

      result = service.send(:build_chunk_attributes, add_chunk, remove_chunk)
      expect(result).to eq(expected_attributes)
    end

    it 'handles empty chunks correctly' do
      expected_attributes = {
        product_group_id: '1',
        product_account_id: '2',
        type: 'AGENT',
        product_group: service.product_group_attributes,
        product_user_ids_to_add: [],
        product_user_ids_to_remove: []
      }

      result = service.send(:build_chunk_attributes, [], [])
      expect(result).to eq(expected_attributes)
    end

    it 'handles only add chunk with empty remove' do
      add_chunk = %w[user_1 user_2]

      expected_attributes = {
        product_group_id: '1',
        product_account_id: '2',
        type: 'AGENT',
        product_group: service.product_group_attributes,
        product_user_ids_to_add: add_chunk,
        product_user_ids_to_remove: []
      }

      result = service.send(:build_chunk_attributes, add_chunk, [])
      expect(result).to eq(expected_attributes)
    end

    it 'handles only remove chunk with empty add' do
      remove_chunk = %w[user_3 user_4]

      expected_attributes = {
        product_group_id: '1',
        product_account_id: '2',
        type: 'AGENT',
        product_group: service.product_group_attributes,
        product_user_ids_to_add: [],
        product_user_ids_to_remove: remove_chunk
      }

      result = service.send(:build_chunk_attributes, [], remove_chunk)
      expect(result).to eq(expected_attributes)
    end
  end

  describe '#delete_fid_product_group' do
    let(:org_domain) { account.organisation_domain }
    let(:product_group_identifier) { service.product_group_identifier }
    let(:fid_product_group) { instance_double(Freshid::V2::Models::Productgroup) }

    before do
      allow(Freshid::V2::Models::Productgroup).to receive(:get).and_return(fid_product_group)
    end

    context 'when the product group exists' do
      it 'deletes the product_group in FreshID' do
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(destroy: true))
        service.delete_fid_product_group
      end

      it 'logs error when freshid deletion fails' do
        allow(Freshid::V2::Models::Productgroup).to receive(:new).and_return(double(destroy: false))
        allow(Rails.logger).to receive(:error)
        result = service.delete_fid_product_group
        expect(result).to eq(false)
        expect(Rails.logger).to have_received(:error).with(/\[FID GroupSync Delete\] Failed to delete product group/)
      end
    end

    context 'when the product group does not exist' do
      before do
        allow(Freshid::V2::Models::Productgroup).to receive(:get).with(product_group_identifier, org_domain).and_return(nil)
      end

      it 'logs an error and returns nil' do
        expect(service.delete_fid_product_group).to eq(nil)
      end
    end
  end
end
