# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Va::Webhook::Trigger do
  include TicketHelper
  it 'test trigger webhook without credentials' do
    test_object = Object.new.extend( Va::Webhook::Trigger)
    act_hash = { request_type: 1, url: Faker::Internet.email, content_type: 1, need_authentication: true, credential_id: '-1', username: Faker::Internet.email, password: encrypt(SecureRandom.hex(6)), content_layout: 1 }
    test_object.instance_variable_set(:@external_attr, {rule: {}, action_node: {}})
    allow(test_object).to receive(:generate_params).and_return({})
    Current.wf_event_trigger_ids = nil
    act_on = create_ticket
    allow(test_object).to receive(:act_hash).and_return(act_hash)
    response = test_object.safe_send(:trigger_webhook, act_on)
    # match uuid from job enqueue
    expect(response).to be_kind_of(String)
  end
  it 'test trigger webhook with credentials' do
    options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['No Auth'], credential_data: {} }
    credential = create_test_credentials(options)
    test_object = Object.new.extend( Va::Webhook::Trigger)
    act_hash = { request_type: 1, url: Faker::Internet.email, content_type: 1, need_authentication: true, credential_id: credential.id, content_layout: 1 }
    test_object.instance_variable_set(:@external_attr, {rule: {}, action_node: {}})
    allow(test_object).to receive(:generate_params).and_return({})
    Current.wf_event_trigger_ids = nil
    act_on = create_ticket
    allow(test_object).to receive(:act_hash).and_return(act_hash)
    response = test_object.safe_send(:trigger_webhook, act_on)
    expect(response).to be_kind_of(String)
    credential.destroy!
  end

  it 'test trigger webhook in change without credentials' do
    test_object = Object.new.extend(Va::Webhook::Trigger)
    act_hash = { request_type: 1, url: Faker::Internet.email, content_type: 1, need_authentication: true, credential_id: '-1', username: Faker::Internet.email, password: encrypt(SecureRandom.hex(6)), content_layout: 1, params: { 'change_id' => '{{change.id}}', 'change_subject' => '{{change.subject}}', 'change_description' => '{{change.description}}', 'approval_comments' => '{{approval.comments}}', 'last_approver_name' => '{{approval.last_approver_name}}' } }
    test_object.instance_variable_set(:@external_attr, { rule: {}, action_node: {} })
    allow(test_object).to receive(:generate_params).and_return({})
    Current.wf_event_trigger_ids = nil
    act_on = Account.current.itil_changes.last
    allow(test_object).to receive(:act_hash).and_return(act_hash)
    allow(test_object).to receive(:triggered_event).and_return({ approval_status: [0, 1] })
    response = test_object.safe_send(:trigger_webhook, act_on)
    # TODO : match uuid from job enqueue
    expect(response).to be_kind_of(String)
  end

  private

  def encrypt(data)
    public_key = OpenSSL::PKey::RSA.new(File.read('config/cert/public.pem'))
    Base64.encode64(public_key.public_encrypt(data))
  end
  def create_test_credentials(options)
    test_creds = Account.current.itil_credentials.new.tap do |credential|
      credential.name = options[:name]
      credential.credential_type = options[:credential_type]
      credential.credential_data = options[:credential_data].deep_stringify_keys!
      credential.last_updated_by = Account.current.users.first.id
      credential.active = 1
      credential.save
    end
    test_creds
  end
end
