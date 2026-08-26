# frozen_string_literal: true

module Workato
  class RecipeUpdater < BaseWorker
    include Constants
    sidekiq_options queue: :workato, retry: 3

    def self.enqueue(params)
      SidekiqWorker.enqueue(self, params)
    end

    def perform(args)
      Rails.logger.info("Workato::RecipeUpdate args :: #{args}")
      enable_alert_recipes(args) if args[:pref].present?
      enable_operational_recipes if args[:recipe_activation]
    end

    private

    def enable_alert_recipes(args)
      enable_connections(args[:connections]) if args[:connections].present?
      process_recipes(args)
    end

    def enable_operational_recipes
      update_operational_recipes
      send_recipe_activation_alert
    end

    def process_recipes(args)
      Rails.logger.info 'Processing Recipes'
      recipes = client.fetch_recipes(folder_id: args[:folder_id])
      err_alert_recipes = recipes.select { |r| [Workato::Constants::RECIPES[:error_alert], Workato::Constants::RECIPES[:recipe_paused_alert]].include?(r[:name]) }
      update_recipes(err_alert_recipes, args)
    end

    def update_recipes(recipes, args)
      recipes.each do |recipe|
        client.start_recipe(id: recipe[:id]) unless recipe[:running] && !args[:pref]
        client.stop_recipe(id: recipe[:id]) if recipe[:running] && !args[:pref]
      end
    end

    def enable_connections(connections)
      connections.each do |connection|
        req_body = client.connector_params(connection)
        client.update_connection({
          id: connection['id'],
          body: req_body
        })
      end
    end

    def update_operational_recipes
      Rails.logger.info 'Updating operational recipes'
      folders = client.fetch_folders
      folders.each do |folder|
        activate_recipes(folder[:id], folder[:name][/\A\S+/])
      end
    end

    def activate_recipes(folder_id, app_name)
      Rails.logger.info 'Activating Recipes'
      Rails.logger.info "Alert enabled? :: #{client.alert_enabled?(app_name)}"
      recipes = client.fetch_recipes(folder_id: folder_id)
      recipes.each do |recipe|
        next if recipe[:folder_id] != folder_id
        next if recipe[:name] == Workato::Constants::RECIPES[:error_alert] && !client.alert_enabled?(app_name)
        client.start_recipe(id: recipe[:id])
      end
    end

    def send_recipe_activation_alert
      Rails.logger.info('Sending Recipe Activation Alert')
      options = {}
      options[:type] = Workato::Constants::ALERT_TYPES[3]
      options[:user_email] = Account.current.invoice_emails
      Workato::AlertNotifier.send_with_sidekiq(:send_mail, options)
    end

    def client
      @client = Workato::Client.new
    end
  end
end
