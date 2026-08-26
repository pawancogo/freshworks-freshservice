# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Helpdesk::NoteActions do

  before_all do
    ActsAsTenant.current_tenant = @account
  end

  it 'should call bcc_drop_box_email and return [], when there is no emails' do
    test_object = Object.new.extend(Helpdesk::NoteActions)
    allow(test_object).to receive(:get_app_config).and_return(false)
    blank_output = test_object.safe_send(:bcc_drop_box_email)
    expect(blank_output).to eq([])
  end

  it 'should call bcc_drop_box_email and return bcc_emails, when there is emails' do
    test_object = Object.new.extend(Helpdesk::NoteActions)
    allow(test_object).to receive(:get_app_config).and_return(false)
    allow_any_instance_of(Workspace).to receive(:bcc_email).and_return('test@temp.com,test2@temp.com')
    test_object.instance_variable_set( '@ticket', @account.reload.tickets.first)

    blank_output = test_object.safe_send(:bcc_drop_box_email)

    expect(blank_output.blank?).to eq(false)
  end
end
