# frozen_string_literal: false

require 'spec_helper'

describe Workflow::BaseSendEmailTransformer do
  include Cmdb::CmdbTestHelper
  include TicketHelper
  include Itil::RequesterGroupHelper
  include SendEmailTransformerHelper
  include GroupHelper

  attr_reader :account, :ticket, :asset, :agent

  ENUM_RECEIPIENTS_INVERTED = Workflow::BaseSendEmailTransformer.const_get(:ENUM_RECEIPIENTS).invert

  before_all do
    @account = Account.fetch_by_id(@account.id).make_current
    config_item = create_config_item
    @ticket = create_ticket
    @asset = create_cmdb_request(item: config_item, requestable: ticket)
  end

  context 'send_email_cc/bcc flag enabled cases' do
    it 'should transform email_to act_hash with user placeholders to execution/presentable format' do
      user = add_new_user(account)
      external_email = Faker::Internet.email
      act_hash = construct_act_hash(email_to: construct_email_hash(user_ids: [
        ENUM_RECEIPIENTS_INVERTED['event_performer'], user.id], external_emails: [external_email]))
      test_instance = described_class.new(act_hash, asset, agent, @ticket)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([agent.email, user.email, external_email])

      # presentable
      test_instance = described_class.new(act_hash, asset, user, @ticket)
      email_data = test_instance.presentable_format
      expect(email_data[:init_data][:user_info][0][:id]).to eql(user.id)
    end

    it 'should initialize_email_options email_to act_hash with user_id v0' do
      act_hash = construct_act_hash(email_to: agent.id.to_s)
      test_instance = described_class.new(act_hash, asset, agent, @ticket)
      test_instance.safe_send(:initialize_email_options)
      expect(test_instance.safe_send(:lookup_data?)).to be_falsey
    end

    it 'should initialize_email_options email_to act_hash as nil with user_id v0' do
      act_hash = construct_act_hash_email_to_as_string(email_to: agent.id.to_s)
      act_hash["email_to"] = nil
      test_instance = described_class.new(act_hash, asset, agent, @ticket)
      test_instance.safe_send(:execution_format)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([agent.email])
    end

    it 'should transform email_to/email_cc act_hash with requester groups placeholders to execution format' do
      rg = add_requester_group(account)
      act_hash = construct_act_hash(
        email_to: construct_email_hash(rg_list: [rg.id]),
        email_cc: construct_email_hash
      )
      test_instance = Workflow::ModuleFactory.get_email_transformer(:asset).new(act_hash, asset, agent, @ticket)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql(rg.requesters.collect(&:email))
      expect(email_data[:email_cc]).to eql([])
    end

    it 'should transform email_to/email_cc act_hash with requester groups as string placeholders to execution format' do
      rg = add_requester_group(account)
      act_hash = construct_act_hash(
        email_to: construct_email_hash(rg_list: [rg.id.to_s]),
        email_cc: construct_email_hash
      )
      test_instance = Workflow::ModuleFactory.get_email_transformer(:asset).new(act_hash, asset, agent, @ticket)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql(rg.requesters.collect(&:email))
      expect(email_data[:email_cc]).to eql([])
    end

    it 'should transform email_to/email_cc act_hash with requester groups placeholders to execution format' do
      group = create_group_with_agents(account, agent_list: [@agent.id])
      act_hash = construct_act_hash(
        email_to: construct_email_hash(ag_list: [group.id]),
        email_cc: construct_email_hash
      )
      test_instance = Workflow::ModuleFactory.get_email_transformer(:asset).new(act_hash, asset, agent, @ticket)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql(group.agents.collect(&:email))
      expect(email_data[:email_cc]).to eql([])
    end
  end

  describe '#event_performer' do
    it 'should handle user presence case' do
      user = add_new_user(account)
      external_email = Faker::Internet.email
      act_hash = construct_act_hash(email_to: construct_email_hash(user_ids: [
        ENUM_RECEIPIENTS_INVERTED['event_performer'], user.id], external_emails: [external_email]))
      test_instance = described_class.new(act_hash, asset, agent, @ticket)
      result = test_instance.safe_send(:resolve_event_performer, test_instance.safe_send(:format_response_data))
      expect(result[0][:id]).to be(agent.id)
    end

    it 'should handle user absence case' do
      user = add_new_user(account)
      external_email = Faker::Internet.email
      act_hash = construct_act_hash(email_to: construct_email_hash(user_ids: [
        ENUM_RECEIPIENTS_INVERTED['event_performer'], user.id], external_emails: [external_email]))
      test_instance = described_class.new(act_hash, asset, nil, @ticket)
      result = test_instance.safe_send(:resolve_event_performer, test_instance.safe_send(:format_response_data))
      expect(result).to be_nil
    end
  end
  describe '#fetch_user_lookup_data_by_type' do
    let(:user_id) { 12345 }
    let(:user_email) { 'user@example.com' }
    let(:user_data) { { id: user_id, email: user_email, name: 'Test User' } }
    let(:act_hash) do
      {
        email_to: { 'resolved_lookup_data' => [user_id] },
        email_bcc: { 'resolved_lookup_data' => [user_id] }
      }
    end
    let(:act_on) { double('ActOn') }
    let(:doer) { double('Doer') }
    let(:transformer) { described_class.new(act_hash, act_on, doer, @ticket) }

    let(:response_data) do
      {
        email_ids: [],
        meta_data: {
          users: [],
          cc_emails: {},
          requester_groups: [],
          agent_groups: [],
          cabs: [],
          external_emails: []
        }
      }
    end

    context 'when fetch_users[user_id.to_i] is present' do
      before do
        allow(transformer).to receive(:fetch_users).and_return({ user_id => user_data })
      end

      it 'adds user email and user data to response_data for :email_to' do
        transformer.send(:fetch_user_lookup_data_by_type, :email_to, response_data)
        expect(response_data[:email_ids]).to include(user_email)
        expect(response_data[:meta_data][:users]).to include(user_data)
      end

      it 'adds user email and user data to response_data for :email_bcc' do
        transformer.send(:fetch_user_lookup_data_by_type, :email_bcc, response_data)
        expect(response_data[:email_ids]).to include(user_email)
        expect(response_data[:meta_data][:users]).to include(user_data)
      end
    end

    context 'when fetch_users[user_id.to_i] is blank' do
      before do
        allow(transformer).to receive(:fetch_users).and_return({})
      end

      it 'does not add anything to response_data for :email_to' do
        transformer.send(:fetch_user_lookup_data_by_type, :email_to, response_data)
        expect(response_data[:email_ids]).to be_empty
        expect(response_data[:meta_data][:users]).to be_empty
      end

      it 'does not add anything to response_data for :email_bcc' do
        transformer.send(:fetch_user_lookup_data_by_type, :email_bcc, response_data)
        expect(response_data[:email_ids]).to be_empty
        expect(response_data[:meta_data][:users]).to be_empty
      end
    end
  end
end
