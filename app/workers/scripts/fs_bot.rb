# frozen_string_literal: true

module Scripts
  # Worker class for executing the FS Bot scripts
  # runs on the scripts queue
  class FsBot < BaseWorker
    sidekiq_options queue: :scripts

    # Executes the script
    #
    # @param args [Hash] The arguments for the script
    # @option args [Boolean] :automation Indicate Whether the script is triggered from automation.
    # @option args [Hash] :custom_fields The custom fields of the service item raised as a hash
    # @option args [String] :file S3 File path to the script to execute
    # @option args [String] :message The message to add to the service item
    # @option args [Integer] :display_id The display ID of the service item raised in fsdevops
    # @option args [String] :requester_id Email ID of the requester who raised the service item
    # @return [void]
    def perform(args)
      FsBotService.new(args).execute
    end
  end
end
