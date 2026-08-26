# frozen_string_literal: true

require_relative '../../spec_helper'

describe Itil::Change, 'encode_display_id', type: :model do
  include Itil::ChangeHelper

  context 'when itsm_watcher_email_fix is enabled' do
    it 'includes delimiter in encoded display id' do
      change = create_change
      change.reload
      allow_any_instance_of(Account).to receive(:itsm_watcher_email_fix?).and_return(true)
      delimiter = change.account.ticket_id_delimiter.presence || '#'
      expect(change.encode_display_id).to eql("[#{delimiter}CHN-#{change.display_id}]")
    end
  end

  context 'when itsm_watcher_email_fix is disabled' do
    it 'excludes delimiter in encoded display id' do
      change = create_change
      change.reload
      allow_any_instance_of(Account).to receive(:itsm_watcher_email_fix?).and_return(false)
      expect(change.encode_display_id).to eql("[CHN-#{change.display_id}]")
    end
  end
end
