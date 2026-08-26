# frozen_string_literal: true

require_relative '../../spec_helper'

describe Itil::ReleasesController, 'encode_display_id', type: :controller do
  include Itil::ReleaseHelper

  before_all do
    release = @account.releases.new(
      FactoryBot.attributes_for(
        :itil_release,
        requester_id: @agent.id,
        planned_start_date_date: DateTime.now,
        planned_end_date_date: DateTime.now + 1.day,
        work_start_date_date: DateTime.now + 2.days,
        work_end_date_date: DateTime.now + 3.days
      )
    )
    release.save
  end

  it 'displays encoded display_id with delimiter when flag enabled' do
    release = @account.releases.last
    allow_any_instance_of(Account).to receive(:itsm_watcher_email_fix?).and_return(true)
    delimiter = release.account.ticket_id_delimiter.presence || '#'
    release.encode_display_id.should be_eql("[#{delimiter}REL-#{release.display_id}]")
  end

  it 'displays encoded display_id without delimiter when flag disabled' do
    release = @account.releases.last
    allow_any_instance_of(Account).to receive(:itsm_watcher_email_fix?).and_return(false)
    release.encode_display_id.should be_eql("[REL-#{release.display_id}]")
  end
end
