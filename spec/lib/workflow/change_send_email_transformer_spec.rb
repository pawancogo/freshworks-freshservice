# frozen_string_literal: false

require 'spec_helper'

describe Workflow::ChangeSendEmailTransformer do
  include SendEmailTransformerHelper
  include Itil::ChangeHelper
  include Itil::ItilModuleHelper
  include Cmdb::CmdbTestHelper

  attr_reader :account, :change, :lookup_field, :agent

  ENUM_RECEIPIENTS_INVERTED = Workflow::BaseSendEmailTransformer.const_get(:ENUM_RECEIPIENTS).invert

  before_all do
    @account = Account.fetch_by_id(@account.id).make_current
    @change = create_change
    @lookup_field = create_change_lookup_field
  end

  context 'send_email_to/cc/bcc flag enabled cases' do

    it 'should transform email_to act_hash with change lookup field to execution format' do
      allow(change).to receive(:field_value).with(lookup_field.name, :id).and_return(agent.id)
      act_hash = construct_act_hash(
        email_to: construct_email_hash(lookup_data: [lookup_field.name])
      )
      test_instance = described_class.new(act_hash, change, agent, @change)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([agent.email])
    end

    it 'should transform when email_to act_hash is a string' do
      allow(change).to receive(:field_value).with(lookup_field.name, :id).and_return(agent.id)
      act_hash = construct_act_hash_email_to_as_string(email_to: agent.id.to_s)
      test_instance = described_class.new(act_hash, change, agent, @change)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([agent.email])
    end

    it 'should transform email_to act_hash with cab_ids to execution format' do
      cab = create_itil_cab
      act_hash = construct_act_hash(
        email_to: construct_email_hash(cab: [cab.id, Faker::Number.number(digits: 2)])
      )
      test_instance = described_class.new(act_hash, change, agent, @change)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([])
    end

    it 'should initialize_email_options email_to act_hash with user_id v0' do
      act_hash = construct_act_hash(email_to: agent.id.to_s)
      test_instance = Workflow::ModuleFactory.get_email_transformer(:change).new(act_hash, change, agent, @change)
      test_instance.safe_send(:initialize_email_options)
    end

    it 'should transform email_to act_hash with service_owners to execution/presentable format' do
      ci = create_config_item({ ci_type_id: account.ci_types.services.id })
      create_cmdb_request(item: ci, requestable: change, item_type: Cmdb::Request::ITEM_TYPE[:cmdb_service])

      ci = create_config_item({ ci_type_id: account.ci_types.services.id })
      ci.agent = agent
      ci.save!
      create_cmdb_request(item: ci, requestable: change, item_type: Cmdb::Request::ITEM_TYPE[:cmdb_service])
      act_hash = construct_act_hash(
        email_to: construct_email_hash(user_ids: [ENUM_RECEIPIENTS_INVERTED['service_owners']])
      )

      # execution
      test_instance = described_class.new(act_hash, change, agent, @change)
      email_data = test_instance.execution_format
      expect(email_data[:email_to]).to eql([agent.email])

      # presentable
      test_instance = described_class.new(act_hash, change, agent, @change)
      email_data = test_instance.presentable_format
      expect(email_data[:init_data][:user_info]).to eql([])
    end
  end
end
