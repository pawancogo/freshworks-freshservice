# frozen_string_literal: true

require 'spec_helper'

RSpec.describe MoveS3DataWorker, type: :worker do
  let(:args) do
    {
      new_s3_path: 'new_path',
      old_bucket: 'old_bucket',
      old_s3_path: 'old_path',
      new_bucket: 'new_bucket'
    }
  end

  it { is_expected.to be_retryable 3 }

  it { is_expected.to be_processed_in :move_s3_data }

  it 'moves S3 data and deletes old data' do
    # Mock the CloudAdapter::Storage.get_object method to return a sample destination object
    source_object = double('Aws::S3::Object')
    allow(CloudAdapter::Storage).to receive(:get_object).with('old_path', 'old_bucket').and_return(source_object)

    # Expect the copy and delete methods to be called with the correct arguments
    expect(CloudAdapter::Storage).to receive(:move).with(source_object, 'new_bucket', 'new_path')

    # Call the perform method of the worker
    MoveS3DataWorker.new.perform(args)
  end
end
