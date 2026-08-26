# frozen_string_literal: true

module Catalog
  class CategoryMovePushtoCentral
    def initialize(params)
      @previous_parent_category_id = params[:previous_parent]
      @current_category_id = params[:category]
      @new_parent_category_id = params[:new_parent]
      @account_id = params[:account]
      @workspace_id = params[:workspace_id]
      @current_user_id = params[:current_user_id]
      @client_ip = params[:client_ip]
    end

    def perform
      init_account_workspace(@account_id, @worspace_id)
      load_user(@current_user_id)
      category_move_push_to_central
    end

    def category_move_push_to_central
      begin
        if @previous_parent_category_id
          previous_parent = load_category(@previous_parent_category_id)
          push_to_central(previous_parent)
        end
        current_category = load_category(@current_category_id)
        if @new_parent_category_id
          new_parent = load_category(@new_parent_category_id)
          push_to_central(new_parent)
        end
        push_parent_names_to_central(previous_parent, current_category, new_parent)
        current_category.safe_send(:handle_configuration_on_update)
        current_category.safe_send(:update_dependency_im_configuration)
        current_category.subtree.where.not(id: current_category.id).find_each(batch_size: 250) do |category|
          category.safe_send(:handle_configuration_on_update)
          category.safe_send(:update_dependency_im_configuration)
          push_to_central(category)
        end
      rescue => e
        NewRelic::Agent.notice_error(e, account_id: Account.current.id)
      end
    end

    def init_account_workspace(account_id, worspace_id)
      @current_account = Account.fetch_by_id(@account_id).make_current
      @current_workspace = Account.current.workspaces.find_by(display_id: @workspace_id).make_current
    end

    def load_user(current_user_id)
      @current_user = Account.current.users.find_by(id: current_user_id)&.make_current
      @actor ||= Enrichment::Actor.new()
    end

    def load_category(category_id)
      @current_workspace.catalog_categories.find_by(id: category_id)
    end

    def push_to_central(category)
      category.safe_send(:push_to_central_v2)
    end

    def push_parent_names_to_central(previous_parent, current_category, new_parent)
      params = current_category.collect_properties_v2
      event_info = params[:event_info]
      event_info[:ip_address] = @client_ip
      prev_parent_name = previous_parent&.name
      new_parent_name = new_parent&.name
      params[:central_changes][:model_changes][:parent_names] = [prev_parent_name, new_parent_name]
      current_category.safe_send(:push_to_central_v2, params)
    end
  end
end
