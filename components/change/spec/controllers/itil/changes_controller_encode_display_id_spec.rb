# frozen_string_literal: true

require_relative '../../spec_helper'

describe Itil::ChangesController, 'encode_display_id', type: :controller do
  include Itil::ChangeHelper

  before do
    @new_change = @account.itil_changes.new(
      FactoryBot.attributes_for(
        :itil_change,
        requester_id: @agent.id,
        subject: Faker::Lorem.sentence,
        planned_start_date_date: DateTime.now,
        planned_end_date_date: DateTime.now + 1.day
      )
    )
    @new_change.save
  end

  it 'displays encoded display_id with delimiter when flag enabled' do
    allow_any_instance_of(Account).to receive(:itsm_watcher_email_fix?).and_return(true)
    delimiter = @new_change.account.ticket_id_delimiter.presence || '#'
    @new_change.encode_display_id.should be_eql("[#{delimiter}CHN-#{@new_change.display_id}]")
  end

  it 'displays encoded display_id without delimiter when flag disabled' do
    allow_any_instance_of(Account).to receive(:itsm_watcher_email_fix?).and_return(false)
    @new_change.encode_display_id.should be_eql("[CHN-#{@new_change.display_id}]")
  end
end
