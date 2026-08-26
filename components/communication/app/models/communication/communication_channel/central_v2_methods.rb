# frozen_string_literal: true

module Communication
  class CommunicationChannel
    module CentralV2Methods
      extend ActiveSupport::Concern

      def collect_properties_v2(options = {})
        # When communication.collect_properties_v2 is called, @central_changes will have the Communication changes. But we need the CommunicationChannel central changes here. Hence this handling
        # Hence we're storing it here and adding it back after the entire central payload is constructed.
        #
        # Example to explain the above described scenario
        # class Test
        # 	def initialize(change = nil)
        # 		@changes = change
        # 	end
        #
        # 	def call
        # 		puts 'Test called'
        # 		puts @changes
        # 	end
        # end
        #
        # class Test1
        # 	def initialize(changes)
        # 		@changes = changes
        # 	end
        #
        # 	def call
        # 		puts 'before test call'
        # 		puts @changes
        # 		Test.new.call
        # 	end
        # end
        #
        # Test.new('test').call
        # Test1.new('test1').call
        #
        #
        # Output
        #
        # Test called
        # test
        # before test call
        # test1
        # Test called
        central_changes = @central_changes
        central_changes.tap { |hsh| hsh[:meta_info].each { |item| item.except!(:join_url, :password) } }
        communication.collect_properties_v2(options).tap do |hsh|
          hsh[:central_changes][:model_changes] = central_changes
        end
      end

      def push_to_central_v2?
        # Push payload only on update as create will already by handled in communications central push.
        transaction_include_any_action?(%i(update))
      end
    end
  end
end
