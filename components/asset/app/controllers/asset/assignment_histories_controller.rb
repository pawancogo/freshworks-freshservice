# frozen_string_literal: true
module Asset
  class AssignmentHistoriesController < Asset::ApplicationController
    skip_before_action :load_object
    around_replica_for(actions: %i[assignment_history])
    skip_before_action :check_privilege, only: [:assignment_history], if: :remove_assignment_history
    before_action :validate_filter_params, :parse_module, only: [:assignment_history]
    before_action :validate_user_id, :check_privilege_for_user, if: -> { params[:module_name] == 'users' }
    before_action :validate_asset, if: -> { params[:module_name] == 'assets' }

    def assignment_history
      render_view(Asset::AssignmentHistoryBlueprint, assignment_history_items(determine_id_field), 200, { root: :assignment_history , view: view_name})
    end

    private

    def determine_id_field
      (params[:module_name] == 'assets') ? :asset_id : :user_id
    end

    def assignment_history_items(id_field)
      (private_api? && params[:module_name] == 'users') ? load_items_for_private_user_view : load_items_for_other_views(id_field)
    end

    def feature_name
      :cmdb
    end

    def scoper
      Cmdb::AssetAssignmentHistory
    end

    def view_name
      if private_api?
        "private_#{params[:module_name].singularize}_assignment_history".to_sym
      else
        "public_#{params[:module_name].singularize}_assignment_history".to_sym
      end
    end

    def assignment_history_query(id_field, id_value)
      # To avoid eager loading used required_association
      required_association = (params[:module_name] == 'users') ? { config_item: [:agent] } : private_api? ? {user: [:avatar]} : :user
      scoper.where(id_field => id_value).includes(required_association, :assigned_by_user, :unassigned_by_user, :assigned_by_source, :unassigned_by_source)
    end

    def parse_module
      @module_id = params[:module_id].to_i
      if params[:module_name] == 'users'
        @user_id = @module_id
      else
        @asset_id = @module_id
      end
    end

    def fetch_user
      @user = User.find_by(id: @user_id)
    end

    def validate_user_id
      fetch_user
      render_errors({ user_id: "User with ID #{@user_id} does not exist" }) if @user.nil?
    end

    def validate_asset
      asset = Cmdb::ConfigItem.find_by(display_id: @asset_id)
      render_errors({ asset_id: "Asset with ID #{@asset_id} not found"}) and return if asset.nil?
      access_denied and return unless current_user.has_asset_permission?(asset)

      @asset_id = asset.id
    end

    def validate_filter_params
      filter = Asset::AssignmentHistoryFilterValidation.new(params)
      render_errors(filter.errors, filter.error_options) unless filter.valid?
    end

    def remove_assignment_history
      return true if private_api? && params[:module_name] == 'users'
    end

    def load_items_for_other_views(id_field)
      id_value = instance_variable_get("@#{id_field.to_s}")
      return [] if id_value.nil?
      assignment_history_query(id_field, id_value).order(created_at: :desc).paginate(page: page, per_page: per_page)
    end

    def load_items_for_private_user_view
      assignment_history_query(:user_id, @user_id).where.not(assigned_till: nil).order(assigned_till: :desc).paginate(page: page, per_page: per_page)
    end

    def check_privilege_for_user
      privilege = @user.agent? ? :view_agents : :view_contacts
      render_request_error(:access_denied, 403) unless current_user.privilege?(privilege)
    end
  end
end
