# frozen_string_literal: true

module ServiceBot
  class Engine < ::Rails::Engine
    isolate_namespace ServiceBot
    # I18n.load_path += Dir[config.root.join('config', 'locales', '*.yml')]

    initializer :views do |_app|
      Dir["#{ServiceBot::Engine.root}/lib/slack_block_kit_helpers/*.rb"].each { |file| require file }
      SlackBlockKitBuilder.configure do |config|
        config.path = "components/service_bot/app/views/service_bot"
        config.prepend SlackBlockKitHelpers::BlockKitHelper
        config.prepend SlackBlockKitHelpers::TicketHelper
      end
    end

    # need to set load paths in advance
    initializer 'ServiceBot Engine', before: :set_load_path do
      require "#{ServiceBot::Engine.root}/config/privileges.rb"
      Rails.application.attach_(self)
    end

    initializer :append_migrations do |app|
      app.config.paths['db/migrate'].concat(config.paths['db/migrate'].expanded) unless app.root.to_s.match(root.to_s + File::SEPARATOR)
    end
  end
end
