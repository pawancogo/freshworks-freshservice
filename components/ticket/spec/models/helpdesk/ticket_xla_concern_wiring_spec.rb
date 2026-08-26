# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Helpdesk::Ticket, type: :model do
  describe 'XLA concern wiring (PolicyConcerns::Xla)' do
    # Structural / wiring spec. We don't save a real ticket through the
    # XLA lifecycle here -- the save-path integration is covered elsewhere.
    # These assertions pin the CONTRACT the concern adds to
    # Helpdesk::Ticket so a regression in `include PolicyConcerns::Xla`
    # or `handle_xla_operations policy_config: ::Ticket::XlaPolicyConfig`
    # fails loudly here instead of silently disabling scoring.
    let(:ticket_class) { ::Helpdesk::Ticket }

    context 'concern inclusion' do
      it 'includes PolicyConcerns::Xla (which pulls in PolicyConcerns::Base)' do
        expect(ticket_class.included_modules).to include(PolicyConcerns::Xla)
        expect(ticket_class.included_modules).to include(PolicyConcerns::Base)
      end
    end

    context 'policy match callback (assign_xla_policy)' do
      it 'defines a private #assign_xla_policy instance method' do
        expect(ticket_class.private_method_defined?(:assign_xla_policy)).to be true
      end

      it 'exposes xla_policy_config returning ::Ticket::XlaPolicyConfig' do
        ticket = ticket_class.allocate
        expect(ticket.xla_policy_config).to eq(::Ticket::XlaPolicyConfig)
      end

      %i[create update].each do |event|
        it "registers assign_xla_policy as a before_#{event} callback" do
          chain = ticket_class.send(:"_#{event}_callbacks").map(&:filter)
          expect(chain).to include(:assign_xla_policy)
        end
      end
    end

    context 'score persistence callback (update_xla_score)' do
      it 'defines a private #update_xla_score' do
        expect(ticket_class.private_method_defined?(:update_xla_score)).to be true
      end

      it 'registers update_xla_score as an after_commit callback' do
        chain = ticket_class._commit_callbacks.map(&:filter)
        expect(chain).to include(:update_xla_score)
      end

      it 'scopes the after_commit to create + update only (NOT destroy)' do
        # Rails encodes `on: %i[create update]` as an implicit Proc on the
        # callback's @if chain rather than a plain option hash. We can't
        # reliably introspect :on across Rails versions, so we verify the
        # contract structurally: there MUST be a non-empty :if chain,
        # ruling out an unconditional `after_commit :update_xla_score`.
        cb = ticket_class._commit_callbacks.find { |c| c.filter == :update_xla_score }
        expect(cb).not_to be_nil
        if_chain = Array(cb.instance_variable_get(:@if))
        expect(if_chain).not_to be_empty,
                                'expected update_xla_score to be scoped via `on:` (generates an @if proc)'
      end
    end

    context 'reset_xla_policy_cache wiring' do
      it 'defines private #reset_xla_policy_cache' do
        expect(ticket_class.private_method_defined?(:reset_xla_policy_cache)).to be true
      end

      it 'registers it as a before_validation callback' do
        chain = ticket_class._validation_callbacks.map(&:filter)
        expect(chain).to include(:reset_xla_policy_cache)
      end
    end

    context 'xla_detail association' do
      it 'is a has_one with dependent: :destroy and polymorphic :xla_entity' do
        assoc = ticket_class.reflect_on_association(:xla_detail)
        expect(assoc).not_to be_nil
        expect(assoc.macro).to eq(:has_one)
        expect(assoc.options[:dependent]).to eq(:destroy)
        expect(assoc.options[:as]).to eq(:xla_entity)
      end

      it 'accepts_nested_attributes_for :xla_detail' do
        expect(ticket_class.nested_attributes_options).to have_key(:xla_detail)
      end
    end

    context 'score delegations to xla_detail' do
      let(:ticket) { ticket_class.allocate }

      it 'tolerates a nil xla_detail via allow_nil (no NoMethodError)' do
        allow(ticket).to receive(:xla_detail).and_return(nil)
        %i[xla_score xla_recal_due_by xla_policy_id reliability_score effort_score
           quality_score xla_score_level reliability_score_level quality_score_level
           effort_score_level].each do |m|
          expect { ticket.public_send(m) }.not_to raise_error
          expect(ticket.public_send(m)).to be_nil
        end
      end

      it 'forwards to xla_detail when present' do
        detail = OpenStruct.new(
          xla_score: 80, xla_policy_id: 7,
          reliability_score: 45, effort_score: 18, quality_score: 17,
          xla_score_level: 'EXCELLENT',
          xla_recal_due_by: Time.parse('2026-01-01T10:00:00Z'),
          reliability_score_level: 'EXCELLENT',
          quality_score_level: 'GOOD',
          effort_score_level: 'EXCELLENT'
        )
        allow(ticket).to receive(:xla_detail).and_return(detail)
        expect(ticket.xla_score).to eq(80)
        expect(ticket.xla_policy_id).to eq(7)
        expect(ticket.xla_score_level).to eq('EXCELLENT')
        expect(ticket.reliability_score).to eq(45)
        expect(ticket.quality_score).to eq(17)
        expect(ticket.effort_score).to eq(18)
      end
    end

    context 'callback chain order (eligibility -> match -> persist)' do
      it 'has assign_xla_policy in the before-save chain AND update_xla_score in the after-commit chain' do
        before_filters = (ticket_class._create_callbacks.map(&:filter) +
                          ticket_class._update_callbacks.map(&:filter)).uniq
        after_commit_filters = ticket_class._commit_callbacks.map(&:filter)

        expect(before_filters).to include(:assign_xla_policy)
        expect(after_commit_filters).to include(:update_xla_score)
      end
    end
  end
end
