# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Utils::AttachmentUrlHandler do
  let(:attachment_id)     { 'abc123' }
  let(:channel_type)      { 'SLACK' }
  let(:channel_unique_id) { 'channel_xyz' }
  let(:attachment_url)    { 'https://s3.amazonaws.com/bucket/file.txt?sig=xyz' }
  let(:attachment)        { { 'id' => attachment_id, 'url' => attachment_url } }

  let(:params) do
    {
      channel_type:      channel_type,
      channel_unique_id: channel_unique_id,
      attachment:        attachment
    }
  end

  subject(:handler) { described_class.new(params: params) }

  describe '#active_url' do
    it 'delegates to ServiceBot::Actions::RealmFiles and returns its result' do
      realm_files_instance =
        instance_double(ServiceBot::Actions::RealmFiles, active_attachment_url: 'https://freshurl.com/file.txt')

      expect(ServiceBot::Actions::RealmFiles).to receive(:new).with(
        realm_file_id:       attachment_id,
        channel_type:        channel_type,
        realm_workspace_id:  channel_unique_id
      ).and_return(realm_files_instance)

      expect(handler.active_url).to eq('https://freshurl.com/file.txt')
    end
  end
end
