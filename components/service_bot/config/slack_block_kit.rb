# frozen_string_literal: true

Dir["#{Rails.root}/lib/slack_block_kit_helpers/*.rb"].each { |file| require file }

SlackBlockKitBuilder.configure do |config|
  config.path = 'app/views/service_bot/'
  config.prepend SlackBlockKitHelpers::BlockKitHelper
  config.prepend SlackBlockKitHelpers::TicketHelper
end
