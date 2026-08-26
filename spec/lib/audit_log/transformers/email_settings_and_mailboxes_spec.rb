# frozen_string_literal: true

require 'spec_helper'
describe AuditLog::Transformers::EmailSettingsAndMailboxes do
  shared_examples :email_transformer do |action|
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'email_settings_and_mailboxes', 'input', "#{action}.json"))) }
    let(:expected_result) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'email_settings_and_mailboxes', 'output', "#{action}.json"))) }

    it "should match the transformation" do
      email_transformer = described_class.new(case_inputs.deep_symbolize_keys!)
      actual_result = email_transformer.transform_description
      expect(actual_result).to match_array(expected_result)
    end
  end

  describe "create" do
    it_behaves_like :email_transformer, 'default_mailbox_create'
    it_behaves_like :email_transformer, 'custom_mailbox_create'
  end

  describe "update" do
    it_behaves_like :email_transformer, 'default_mailbox_update_from_group_to_none'
    it_behaves_like :email_transformer, 'update_default_to_custom_mailbox'
    it_behaves_like :email_transformer, 'empty_updates'
  end

  describe 'msp_update' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:msp_account?).and_return(true)
    end
    it_behaves_like :email_transformer, 'create_mailbox_for_msp'
    it_behaves_like :email_transformer, 'update_primary_role'
  end

  describe 'destroy' do
    it_behaves_like :email_transformer, 'mailbox_destroy'
  end

end

