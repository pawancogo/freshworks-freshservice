# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Account::Itsm::ContactFields, type: :model do
  describe '#call', account_mode: :itsm do
    before do
      @account.contact_form.destroy
      allow_any_instance_of(described_class).to receive(:current_account).and_return(@account)
    end

    it 'creates contact fields with correct attributes' do
      described_class.call
      contact_form = ContactForm.first
      additional_info_group = UserFieldGroup.find_by(api_name: 'additional_information')
      email_field = ContactField.find_by(name: 'email')
      expect(email_field).to have_attributes(
        label: 'Email',
        required_for_agent: true,
        visible_in_portal: true,
        editable_in_portal: false,
        editable_in_signup: true,
        required_in_portal: true,
        field_type: :default_email,
        contact_form_id: contact_form.id,
        user_field_group_id: additional_info_group.id
      )
      basic_info_group = UserFieldGroup.find_by(api_name: 'basic_information')
      expect(ContactField.where(user_field_group_id: basic_info_group.id).count).to eq(7)
      expect(ContactField.where(user_field_group_id: additional_info_group.id).count).to eq(10)
      expect(ContactField.exists?(name: 'ticket_workspace_head')).to be false
    end
  end
end
