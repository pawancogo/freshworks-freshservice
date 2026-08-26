# frozen_string_literal: true
module Workato
  class RecipesController < Workato::ApplicationController
    skip_before_action :load_object, :build_object

    def index
      folders = client.fetch_folders(parent_id: params[:folder_id])
      visible_folder = client.visible_folder(folders)
      recipes = client.fetch_recipes(folder_id: visible_folder[:id]) if visible_folder.present?
      if client.error.present?
        render_errors(recipes: client.error)
      else
        render_view(Workato::RecipeBlueprint, recipes, :ok, view: :private_api_index)
      end
    end

    def start
      client.start_recipe(id: params[:id])
      render_errors(recipe: client.error) if client.error.present?
    end

    def stop
      client.stop_recipe(id: params[:id])
      render_errors(recipe: client.error) if client.error.present?
    end

    def create
      recipe_params = params[:recipe]
      return if fetch_child_folder_id(recipe_params)
      recipe = client.create_recipe(body: params)
      client.error.present? ? render_errors(recipe: client.error) : render_data(recipe)
    end

    def clone
      recipe_params = params[:recipe]
      return if fetch_child_folder_id(recipe_params)
      client.clone_recipe(id: params[:id], body: { folder_id: recipe_params[:folder_id] })
      render_errors(recipe: client.error) if client.error.present?
    end

    private

    # Common method for resolving visible folder and replacing IDs
    def fetch_child_folder_id(source_params)
      if source_params.blank? || source_params.empty?
        render_errors(recipe: 'Missing recipe parameters')
        return true
      end
      folder_id = source_params.delete(:parent_folder_id)
      if folder_id.blank?
        render_errors(recipe: 'Missing recipe parameters')
        return true
      end

      folders = client.fetch_folders(parent_id: folder_id)
      visible_folder = client.visible_folder(folders)
      if visible_folder.blank?
        render_errors(recipe: 'No visible folder found for the given folder_id')
        return true
      end

      source_params[:folder_id] = visible_folder[:id].to_s
      false
    end

    def validate_filter_params
      super :folder_id
    end

    def private_api?
      false
    end

    def client
      @client ||= Workato::Client.new
    end
  end
end
