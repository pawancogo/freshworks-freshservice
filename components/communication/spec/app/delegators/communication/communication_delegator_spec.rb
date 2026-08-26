# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Communication::CommunicationDelegator do
  include CommunicationHelper
  include CommunicationChannelHelper
  include GroupHelper
  include Itil::RequesterGroupHelper

  let(:object_record) { account.tickets.first }
  let(:sender) { account.technicians.first }
  let(:params) { communication_params(object_record, sender) }

  before { @agent.make_current }
  describe '#validate_sender_id' do
    context 'when the sender_id is valid' do
      it 'does not add errors' do
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_truthy
        expect(delegator.errors).not_to include(:sender_id)
      end
    end

    context 'when the sender_id is invalid' do
      it 'adds errors' do
        params[:sender_id] = Faker::Number.number(digits: 5).to_i
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_falsey
        expect(delegator.errors).to be_of_kind(:sender_id, :invalid_agent)
      end
    end
  end

  describe '#validate_sender_email' do
    context 'when the sender_email is valid' do
      it 'does not add errors' do
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_truthy
        expect(delegator.errors).not_to include(:sender_email)
      end
    end

    context 'when the sender_email is invalid' do
      it 'adds errors' do
        params[:sender_email] = Faker::Internet.email
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_falsey
        expect(delegator.errors).to be_of_kind(:sender_email, :invalid_contact_email)
      end
    end
  end

  describe '#sender_id_email_mapping' do
    context 'when sender_email & sender_id does not match ' do
      it 'adds errors' do
        params[:sender_email] = Faker::Internet.email
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_falsey
        expect(delegator.errors).to be_of_kind(:sender_email, :invalid_sender_id_email)
      end
    end

    context 'when sender_email & sender_id matches' do
      it 'does not add errors' do
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_truthy
        expect(delegator.errors).not_to include(:sender_email)
      end
    end
  end

  describe '#validate_notifier_id' do
    context 'when channels are not present' do
      it 'does not call any validation methods' do
        params.delete(:channels)
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_truthy
        expect(delegator).not_to receive(:validate_requester_group)
        expect(delegator).not_to receive(:validate_agent_group)
        expect(delegator).not_to receive(:validate_agent)
        expect(delegator).not_to receive(:validate_requester)
      end
    end

    context 'when channels are present' do
      context 'when notifiers are present' do
        let(:agent) do
          add_agent_to_account(account, { 'first_name' => 'MIM', 'last_name' => 'Agent', 'email' => Faker::Internet.email, active: 1 })
        end

        let(:requester) do
          add_new_user(account)
        end

        let(:group) do
          create_group_with_agents(account, { agent_list: [agent.user.id] })
        end

        let(:requester_group) do
          add_manual_requester_group(account, { requester_id: [requester.id] })
        end

        let(:agent_as_notifiers) do
          [{ id: agent.user.id, type: Communication::Constants::NOTIFIER_TYPES_BY_NAME['agent'], address: agent.user.email }]
        end

        let(:requester_as_notifiers) do
          [{ id: requester.id, type: Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester'], address: requester.email }]
        end

        let(:grp_as_notifiers) do
          [{ id: group.id, type: Communication::Constants::NOTIFIER_TYPES_BY_NAME['agent_group'], address: group.name }]
        end

        let(:req_grp_as_notifiers) do
          [{ id: requester_group.id, type: Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester_group'], address: requester_group.name }]
        end

        let(:email_notifiers) do
          [{ type: Communication::Constants::NOTIFIER_TYPES_BY_NAME['email'], address: Faker::Internet.email }]
        end

        it 'calls the respective validation methods for each notifier' do
          params[:channels][0].delete(:notifiers)
          params[:channels][0][:notifiers] = requester_as_notifiers
          params[:channels][0][:notifiers].concat(agent_as_notifiers)
          params[:channels][0][:notifiers].concat(grp_as_notifiers)
          params[:channels][0][:notifiers].concat(req_grp_as_notifiers)
          params[:channels][0][:notifiers].concat(email_notifiers)
          delegator = described_class.new(params)
          expect(delegator).to receive(:validate_requester_group).once
          expect(delegator).to receive(:validate_agent_group).once
          expect(delegator).to receive(:validate_agent).once
          expect(delegator).to receive(:validate_requester).once
          expect(delegator.valid?).to be_truthy
        end
      end

      context 'when notifiers are not present' do
        it 'calls the respective validation methods for each notifier' do
          params[:channels][0].delete(:notifiers)
          delegator = described_class.new(params)
          expect(delegator).not_to receive(:validate_requester_group)
          expect(delegator).not_to receive(:validate_agent_group)
          expect(delegator).not_to receive(:validate_agent)
          expect(delegator).not_to receive(:validate_requester)
          expect(delegator.valid?).to be_truthy
        end
      end
    end
  end

  describe '#validate_requester_group' do
    let(:requester_group) { create_requester_group(account) }

    context 'when the group is valid' do
      it 'does not add errors' do
        params[:channels][0][:notifiers][0][:type] = Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester_group']
        params[:channels][0][:notifiers][0][:id] = requester_group.id
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_truthy
        expect(delegator.errors).not_to include(:channels)
      end
    end

    context 'when the group is invalid' do
      it 'adds errors' do
        params[:channels][0][:notifiers][0][:type] = Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester_group']
        params[:channels][0][:notifiers][0][:id] = Faker::Number.number(digits: 5).to_i
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_falsey
        expect(delegator.errors).to be_of_kind(:channels, :invalid_group)
      end
    end
  end

  describe '#validate_agent_group' do
    let(:group) { create_group(account) }

    context 'when the group is valid' do
      it 'does not add errors' do
        params[:channels][0][:notifiers][0][:type] = Communication::Constants::NOTIFIER_TYPES_BY_NAME['agent_group']
        params[:channels][0][:notifiers][0][:id] = group.id
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_truthy
        expect(delegator.errors).not_to include(:channels)
      end
    end

    context 'when the group is invalid' do
      it 'adds errors' do
        params[:channels][0][:notifiers][0][:type] = Communication::Constants::NOTIFIER_TYPES_BY_NAME['agent_group']
        params[:channels][0][:notifiers][0][:id] = Faker::Number.number(digits: 5).to_i
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_falsey
        expect(delegator.errors).to be_of_kind(:channels, :invalid_group)
      end
    end
  end

  describe '#validate_agent' do
    context 'when the agent is valid' do
      it 'does not add errors' do
        params[:channels][0][:notifiers][0][:type] = Communication::Constants::NOTIFIER_TYPES_BY_NAME['agent']
        params[:channels][0][:notifiers][0][:id] = sender.id
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_truthy
        expect(delegator.errors).not_to include(:channels)
      end
    end

    context 'when the agent is unverified' do
      it 'does not add errors' do
        # Memoize sender (and thus params' sender_id) before adding another technician;
        # otherwise technicians.first can become the new inactive agent and validate_sender_id fails.
        sender
        agent = add_agent_to_account(account, { 'first_name' => 'MIM', 'last_name' => 'Agent', 'email' => Faker::Internet.email, active: 0 })
        agent.user.clear_agent_list_cache
        params[:channels][0][:notifiers][0][:type] = Communication::Constants::NOTIFIER_TYPES_BY_NAME['agent']
        params[:channels][0][:notifiers][0][:id] = agent.user_id
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_truthy
        expect(delegator.errors).not_to include(:channels)
      end
    end

    context 'when the agent is invalid' do
      it 'adds errors' do
        params[:channels][0][:notifiers][0][:type] = Communication::Constants::NOTIFIER_TYPES_BY_NAME['agent']
        params[:channels][0][:notifiers][0][:id] = Faker::Number.number(digits: 5).to_i
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_falsey
        expect(delegator.errors).to be_of_kind(:channels, :invalid_agent)
      end
    end
  end

  describe '#validate_requester' do
    context 'when the requester is valid' do
      it 'does not add errors' do
        params[:channels][0][:notifiers][0][:type] = Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester']
        params[:channels][0][:notifiers][0][:id] = account.requesters.active(true).first.id
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_truthy
        expect(delegator.errors).not_to include(:channels)
      end
    end

    context 'when the requester is unverified' do
      it 'does not add errors' do
        requester = account.requesters.first
        requester.active = false # Unvefified user will have this set to false
        requester.save!
        params[:channels][0][:notifiers][0][:type] = Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester']
        params[:channels][0][:notifiers][0][:id] = requester.id
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_truthy
        expect(delegator.errors).not_to include(:channels)
      ensure
        requester.active = true
        requester.save!
      end
    end

    context 'when the requester is invalid' do
      it 'adds errors' do
        params[:channels][0][:notifiers][0][:type] = Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester']
        params[:channels][0][:notifiers][0][:id] = Faker::Number.number(digits: 5).to_i
        delegator = described_class.new(params)
        expect(delegator.valid?).to be_falsey
        expect(delegator.errors).to be_of_kind(:channels, :invalid_requester)
      end
    end
  end
end
