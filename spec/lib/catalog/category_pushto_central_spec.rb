# frozen_string_literal: true

require 'spec_helper'

describe Catalog::CategoryPushtoCentral, type: :unit do
  include Catalog::ItemHelper

  let(:category) { Account.current.workspaces.first.catalog_categories.first }
  let(:sub_category_info) do
    [
      {
        id: category.id,
        name: category.name,
        created_at: category.created_at,
        updated_at: category.updated_at,
        workspace_id: category.workspace_id,
        position: category.position,
        visibility: category.visibility
      }
    ]
  end
  let(:params) do
    {
      sub_category_info_detail: sub_category_info,
      account: @account.id,
      workspace_id: @account.workspaces.first.display_id,
      current_user_id: @account.users.first.id,
      client_ip: '127.0.0.1'
    }
  end

  subject(:service) { described_class.new(params) }

  describe '#get_payload' do
    before do
      service.send(:init_account_workspace, @account.id, @account.workspaces.first.display_id)
      service.send(:load_user, @account.users.first.id)
    end

    it 'includes freshid_account_id in the payload' do
      payload = service.send(:get_payload, sub_category_info.first.with_indifferent_access)
      expect(payload).to have_key(:freshid_account_id)
      expect(payload[:freshid_account_id]).to eq(Account.current.freshid_account_id.to_s)
    end

    it 'includes account_id in the payload' do
      payload = service.send(:get_payload, sub_category_info.first.with_indifferent_access)
      expect(payload[:account_id]).to eq(Account.current.id.to_s)
    end
  end
end
