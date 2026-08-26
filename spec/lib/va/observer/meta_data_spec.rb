# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Va::Observer::MetaData do

  include TicketHelper
  include Va::Observer::Util

  setup :activate_authlogic

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @ticket = create_ticket
  end

  before(:each) do
    login_admin
  end

  let(:dummy_class) { Class.new { include Va::Observer::MetaData } }
  let(:instance) { dummy_class.new }
  let(:s3_bucket) { 'test-bucket' }
  let(:file_name) { "workflow_meta_data/test_jid_123.txt" }
  let(:model_changes) { { "status" => %w("open", "closed") } }

  before do
    allow(Current).to receive(:wf_jid).and_return('test_jid')
    allow(instance).to receive(:id).and_return(123)
    allow(instance).to receive(:system_trigger?).and_return(true)
    allow(S3_CONFIG).to receive(:[]).with(:bucket).and_return(s3_bucket)
  end

  describe '#file_name' do
    it 'returns the correct file name format' do
      expect(instance.file_name).to eq(file_name)
    end
  end

  describe '#metadata_file?' do
    it 'returns true if file exists in S3' do
      allow(CloudAdapter::Storage).to receive(:exists?).with(file_name, s3_bucket).and_return(true)
      expect(instance.metadata_file?).to be_truthy
    end

    it 'returns false if file does not exist in S3' do
      allow(CloudAdapter::Storage).to receive(:exists?).with(file_name, s3_bucket).and_return(false)
      expect(instance.metadata_file?).to be_falsey
    end
  end

  describe '#save_metadata' do
    before { allow(Current).to receive(:wf_locked).and_return(true) }

    it 'saves metadata when conditions are met' do
      allow(instance).to receive(:write_metadata).and_return(true)
      allow(instance).to receive(:model_changes).and_return(true)
      expect(instance.save_metadata).to be true
    end

    it 'does not save metadata when system_trigger? is false' do
      allow(instance).to receive(:system_trigger?).and_return(false)
      expect(instance.save_metadata).to be false
    end
  end

  describe '#write_metadata' do
    it 'writes metadata to storage' do
      allow(instance).to receive(:fetch_saved_changes).and_return(model_changes)
      expect(CloudAdapter::Storage).to receive(:store).with(file_name, kind_of(String), s3_bucket)
      instance.write_metadata
    end

    it 'logs an error when marshalling fails' do
      allow(instance).to receive(:fetch_saved_changes).and_raise(StandardError, 'Marshal Error')
      expect(Rails.logger).to receive(:info).with(/Error while marshal dump/)
      instance.write_metadata
    end
  end

  describe '#read_metadata' do
    before { allow(instance).to receive(:metadata_file?).and_return(true) }

    it 'returns model changes when metadata exists' do
      allow(instance).to receive(:fetch_saved_changes).and_return(model_changes)
      expect(instance.read_metadata).to eq(model_changes)
    end

    it 'logs an error when reading metadata fails' do
      allow(instance).to receive(:fetch_saved_changes).and_raise(StandardError, 'Marshal Load Error')
      expect(Rails.logger).to receive(:info).with(/Error while marshal load/)
      instance.read_metadata
    end
  end

  describe '#load_metadata' do
    it 'loads metadata successfully' do
      allow(CloudAdapter::Storage).to receive(:read).with(file_name, s3_bucket).and_return(Marshal.dump(model_changes))
      expect(instance.load_metadata).to eq(model_changes)
    end

    it 'returns an empty hash if metadata file is missing' do
      allow(CloudAdapter::Storage).to receive(:read).with(file_name, s3_bucket).and_raise(Aws::S3::Errors::NoSuchKey.new(nil, 'NoSuchKey'))
      expect(instance.load_metadata).to eq({})
    end
  end

  describe '#delete_metadata' do
    it 'deletes metadata from storage' do
      expect(CloudAdapter::Storage).to receive(:delete).with(file_name, s3_bucket)
      instance.delete_metadata
    end
  end

  describe '#fetch_saved_changes' do
    let(:saved_metadata) { { "status" => %w("pending", "approved") } }

    before do
      allow(instance).to receive(:model_changes).and_return(model_changes)
      allow(instance).to receive(:load_metadata).and_return(saved_metadata)
    end

    it 'merges saved metadata with model changes' do
      expect(instance.fetch_saved_changes).to eq({ "status" => %w("pending", "closed") })
    end
  end
end
