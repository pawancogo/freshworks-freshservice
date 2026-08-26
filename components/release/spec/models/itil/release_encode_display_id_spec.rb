# frozen_string_literal: true

require_relative '../../spec_helper'

describe Itil::Release, 'encode_display_id', type: :model do
  include Itil::ReleaseHelper

  let(:release) { create_release({ requester_id: @agent.id }) }

  context 'when itsm_watcher_email_fix is enabled' do
    it 'includes delimiter in encoded display id' do
      allow_any_instance_of(Account).to receive(:itsm_watcher_email_fix?).and_return(true)
      delimiter = release.account.ticket_id_delimiter.presence || '#'
      expect(release.encode_display_id).to eql("[#{delimiter}REL-#{release.display_id}]")
    end
  end

  context 'when itsm_watcher_email_fix is disabled' do
    it 'excludes delimiter in encoded display id' do
      allow_any_instance_of(Account).to receive(:itsm_watcher_email_fix?).and_return(false)
      expect(release.encode_display_id).to eql("[REL-#{release.display_id}]")
    end
  end
end
