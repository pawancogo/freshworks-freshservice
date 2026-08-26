# frozen_string_literal: true
module RuboCop
  module Cop
    class SidekiqTestingModeWithoutBlock < Base
      # Identifies usages of Sidekiq's testing modes :inline!, :fake!, :disable!
      # without a block. From Sidekiq's testing guide, it is suggested to use
      # Sidekiq::Testing.inline! to avoid leaking the setting into other tests
      # https://github.com/sidekiq/sidekiq/wiki/Testing#testing-workers-inline
      #
      # # bad
      # it 'should enqueue offboarding_request payload for create' do
      #   Sidekiq::Testing.inline!
      #   ...
      #   4.times { expect(FsLogger.instance(:central)).to receive(:info) }
      #   @test_offb_req.safe_send(:push_to_central_v2)
      #   @test_offb_req.save
      # end
      #
      # # good
      # it 'should enqueue offboarding_request payload for create', :sidekiq_testing_inline do
      #   Sidekiq::Testing.inline!
      #   ...
      #   4.times { expect(FsLogger.instance(:central)).to receive(:info) }
      #   @test_offb_req.safe_send(:push_to_central_v2)
      #   @test_offb_req.save
      # end
      #
      # #bad
      # context "#from fulfill SR - consumable" do
      #   before do
      #     @account.reload
      #     Sidekiq::Testing.inline!
      #   end
      # end
      #
      # #good
      # context "#from fulfill SR - consumable", :sidekiq_testing_inline do
      #   before do
      #     @account.reload
      #   end
      # end

      MSG = 'Avoid using Sidekiq::Testing modes without a block. Refer sidekiq_testing_mode_without_block.rb for block usage example'
      RESTRICT_ON_SEND = [:inline!, :fake!, :disable!].freeze

      def on_send(node)
        return unless sidekiq_testing_mode_call?(node)
        add_offense(node) unless block_provided?(node)
      end

      def sidekiq_testing_mode_call?(node)
        node.receiver&.const_type? && node.receiver.const_name == 'Sidekiq::Testing'
      end

      def block_provided?(node)
        return false unless (parent = node.parent)
        return false unless parent.type == :block
        parent.children.first == node
      end
    end
  end
end
