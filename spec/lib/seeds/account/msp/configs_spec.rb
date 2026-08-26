# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Account::Msp::Configs, type: :model do
  let(:global_workspace) { Account.current.global_workspace_from_cache }

  describe '.call' do
    it 'calls the seed method of the subclass' do
      expect_any_instance_of(described_class).to receive(:seed).once
      described_class.call
    end

    it 'does not seed if account is cloned' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      expect_any_instance_of(described_class).not_to receive(:seed_ticket_closure_rules)
      described_class.call
    end
  end

  describe '#seed' do
    it 'calls seed_ticket_closure_rules if the account is not cloned' do
      expect_any_instance_of(described_class).to receive(:seed_ticket_closure_rules)
      described_class.new.send(:seed)
    end
  end

  describe '#seed_ticket_closure_rules' do
    context 'when service catalog is not enabled' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:service_catalog).and_return(false)
      end

      it 'seeds only incident closure rules for the global workspace' do
        expected_config = {
          ticket: { incident: { closed: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved],
                                resolved: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved] } },
          workspace: global_workspace
        }

        expect(Config).to receive(:ws_closure_rules_ticket=).with(expected_config)
        expect(Config).to receive(:clear_cache_for).with(:ws_closure_rules_ticket, global_workspace.display_id)

        described_class.new.send(:seed_ticket_closure_rules)
      end
    end

    context 'when service catalog is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:service_catalog).and_return(true)
      end

      it 'seeds both incident and service request closure rules for the global workspace' do
        expected_config = {
          ticket: {
            incident: {
              closed: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved],
              resolved: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved]
            },
            service_request: {
              closed: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved],
              resolved: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved]
            }
          },
          workspace: global_workspace
        }

        expect(Config).to receive(:ws_closure_rules_ticket=).with(expected_config)
        expect(Config).to receive(:clear_cache_for).with(:ws_closure_rules_ticket, global_workspace.display_id)

        described_class.new.send(:seed_ticket_closure_rules)
      end
    end
  end

  describe '#ticket_types_closure_config' do
    let(:instance) { described_class.new }

    context 'when service catalog is not enabled' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:service_catalog).and_return(false)
      end

      it 'returns only incident closure config' do
        expected_config = {
          incident: {
            closed: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved],
            resolved: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved]
          }
        }

        expect(instance.send(:ticket_types_closure_config)).to eq(expected_config)
      end
    end

    context 'when service catalog is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:service_catalog).and_return(true)
      end

      it 'returns both incident and service request closure config' do
        expected_config = {
          incident: {
            closed: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved],
            resolved: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved]
          },
          service_request: {
            closed: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved],
            resolved: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved]
          }
        }

        expect(instance.send(:ticket_types_closure_config)).to eq(expected_config)
      end
    end
  end

  describe 'closure rules helper integration' do
    include Admin::ClosureRulesHelper

    context 'when service catalog is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:service_catalog).and_return(true)
      end

      it 'includes service_request in msp_type_keys' do
        expect(msp_type_keys).to eq([:incident, :service_request])
      end
    end

    context 'when service catalog is not enabled' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:service_catalog).and_return(false)
      end

      it 'returns only incident in msp_type_keys' do
        expect(msp_type_keys).to eq([:incident])
      end
    end
  end

  describe '#status_based_config' do
    let(:instance) { described_class.new }

    it 'returns the same config for both closed and resolved statuses' do
      expected_config = {
        closed: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved],
        resolved: %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved]
      }

      expect(instance.send(:status_based_config)).to eq(expected_config)
    end
  end

  describe '#current_account' do
    it 'returns the current account' do
      expect(described_class.new.send(:current_account)).to eq(@account)
    end
  end
end
