# frozen_string_literal: true

require 'spec_helper'

shared_examples_for :AccountDataVersion do |account_association|
  let(:object) { @account.send(account_association).first }

  it 'should trigger update_version_timestamp on commit' do
    allow(object).to receive(:update_version_timestamp?).and_return(true)
    expect(object).to receive(:update_version_timestamp).once
    # should ideally test like `object.run_callbacks(:commit)`
    # But that causes NilClass exception since many callbacks are using @model_changes without nil check
    object.updated_at = Time.now + rand(1..9)
    object.save
  end

  it 'update_version_timestamp should update version' do
    before_val = DataVersion::Account.get(@account.id)
    object.send(:update_version_timestamp)
    expect(DataVersion::Account.get(@account.id)).not_to eq(before_val)
  end
end
