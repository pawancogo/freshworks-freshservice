# frozen_string_literal: true

module Workato
  module Recipe
    def fetch_recipes(options = {})
      http_parameter = construct_params_for_http(:fetch_recipes, { id: @external_id, folder_id: options[:folder_id] })
      res_data = process_request(http_parameter)
      res_data.try(:[], :result)
    end

    def start_recipe(options = {})
      Rails.logger.info "Starting Recipe: #{options[:id]}"
      http_parameter = construct_params_for_http(:start_recipe, { id: @external_id, recipe_id: options[:id]})
      process_request(http_parameter)
    end

    def stop_recipe(options = {})
      Rails.logger.info "Stopping Recipe: #{options[:id]}"
      http_parameter = construct_params_for_http(:stop_recipe, { id: @external_id, recipe_id: options[:id]})
      process_request(http_parameter)
    end

    def create_recipe(options = {})
      Rails.logger.info "Creating Recipe: #{options[:id]}"
      http_parameter = construct_params_for_http(:create_recipe, { id: @external_id, body: options[:body]})
      process_request(http_parameter)
    end

    def clone_recipe(options = {})
      Rails.logger.info "Cloning Recipe: #{options[:id]}"
      http_parameter = construct_params_for_http(:clone_recipe, { id: @external_id, recipe_id: options[:id], body: options[:body]})
      process_request(http_parameter)
    end

    def stop_all_recipes(options = {})
      Rails.logger.info "Stopping All Recipes"
      recipes = fetch_recipes
      recipes.each do |recipe|
        stop_recipe(id: recipe[:id])
      end
    end
  end
end
