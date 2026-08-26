# frozen_string_literal: true

require 'spec_helper'
require 'sidekiq/testing'
require Rails.root.join('spec/lib/data_version/model_spec.rb')

describe Helpdesk::Tag do
  include TicketHelper

  it 'should clear_tags cache' do
    Account.current.tags_from_cache
    Account.current.safe_send(:remove_instance_variable, '@tags_from_cache')
    ticket = create_ticket({ status: 2 })
    ticket.tags.create(name: "Ticket - #{Faker::Name.name}", account_id: @account.id)
    Account.current.tags_from_cache
    Account.current.clear_tags_from_cache
    expect(Account.current.tags_from_cache.present?).to be_truthy
  end

end

describe Helpdesk::TagUse, '#send_tag_update_on_first_workspace_use' do
  let(:tag) { @account.tags.create!(name: 'ABC') }
  let(:tag_use) do
    described_class.new(
      account_id: @account.id,
      tag_id: tag.id,
      workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
      taggable_type: 'Helpdesk::Ticket',
      taggable_id: 1
    )
  end

  before { allow(tag_use).to receive(:tags).and_return(tag) }

  it 'pushes to central when tag is first used in workspace' do
    allow(tag_use).to receive(:tag_already_used_in_workspace?).and_return(false)
    expect(tag).to receive(:push_to_central_v2)
    tag_use.send(:send_tag_update_on_first_workspace_use)
  end

  it 'does not push when tag is already used in the workspace' do
    allow(tag_use).to receive(:tag_already_used_in_workspace?).and_return(true)
    expect(tag).not_to receive(:push_to_central_v2)
    tag_use.send(:send_tag_update_on_first_workspace_use)
  end
end
