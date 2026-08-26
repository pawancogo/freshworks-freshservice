# frozen_string_literal: true

module Channel
  module Internal
    class UsersController < ::ApiUsersController
      include Channel::Internal::InternalServicesConcern
      include Channel::Internal::FilterPreferencesConcern
      before_action :validate_params, only: [:query]
      before_action :validate_v2_filter_params, only: [:v2_index]
      before_action :load_objects, except: [:v2_index, :show]
      before_action :load_v2_objects, only: [:v2_index]
      skip_before_action :load_object, only: [:query, :v2_index]
      skip_before_action :check_account_state, only: [:v2_index]

      ALLOWED_TYPES = [User::USER_TYPE_CODE[:system_user]].freeze

      def index
        set_ocs_in_sync
        @response_data = UserBlueprint.render_as_hash(@items, view: :ocs_internal, root: :users)
        render '/response'
      end

      def query
        render_view(UserBlueprint, @items, :ok, { view: :internal_user_contact_details, root: :users })
      end

      def v2_index
        @response_data = UserBlueprint.render_as_hash(@items, view: v2_index_view_by_param, get_guest_user_email: true, include_delegation: include_delegation_param?, root: :users)
        render '/response'
      end

      def show
        include_params = params[:include]
        @json_response = UserBlueprint.render(@item, {
          view: :employee_journey_internal,
          include_ws_prv: include_params&.include?('workspace_privileges'),
          include_jny_admin_priv: include_params&.include?('jny_admin_privileges'),
          root: :user
        })
        render '/json_response'
      end

      private

      def include_delegation_param?
        params[:include]&.include?('delegation')
      end

      def load_objects
        if current_action?('query')
          @items = scoper.visible.where(email: permitted_params[:emails])
        else
          @items = scoper.where(id: params[:ids]).eager_load(:groups)
        end
      end

      def load_v2_objects
        if params[:emails].present?
          @items = fetch_users_from_email
        else
          @items = scoped_v2_items
        end
        preload_delegation_for_v2! if include_delegation_param?
      end

      def scoped_v2_items
        scope = base_scope
        scope = scope.where(user_role: params[:type].to_i) if params[:type].present?
        scope = scope.where(id: params[:ids].split(',')) if params[:ids].present?
        scope = scope.limit(params[:limit].to_i) if params[:limit].present?
        scope || []
      end

      def preload_delegation_for_v2!
        return if @items.blank?

        associations = { delegation: :delegatee }
        if @items.is_a?(ActiveRecord::Relation)
          @items = @items.includes(associations)
        else
          ActiveRecord::Associations::Preloader.new(records: @items, associations: associations).call
        end
      end

      def v2_index_view_by_param
        params[:basic_view].eql?('true') ? :channel_internal_basic : :employee_journey_internal
      end

      def base_scope
        return Account.current.all_users_including_guest if params[:include_guest_user].eql?('true') || params[:type].present?
        scoper
      end

      def fetch_users_from_email
        Account.current.user_emails.where(email: params[:emails].split(',').map(&:strip)).includes(:user).map(&:user)
      end

      def set_ocs_in_sync
        @items.each do |user|
          next if user.ocs_in_sync?
          user.update_columns(text_uc01: user.text_uc01.deep_merge(user_preferences: { ocs_in_sync: true }))
        end
      end

      def validate_v2_filter_params
        return if params[:type].present? && ALLOWED_TYPES.include?(params[:type].to_i) && params[:limit].present? && params[:limit].to_i > 0
        return if params[:ids].present?
        return if params[:emails].present?

        render_error_and_return(:invalid_filter_params, :bad_request)
      end

      def validate_url_params
        params.permit(*ApiConstants::DEFAULT_PARAMS, *ApiConstants::USER_SHOW_FIELDS, %w(include))
      end

      def validate_filter_params
        render_error_and_return(:blank_user_ids, :bad_request) if params[:ids].blank?
        params[:ids] = params[:ids]&.split(',')
      end

      def permitted_params
        @permitted_params ||= params.require(:user).permit(emails: [])
      end

      def validate_params
        validator = UserValidation.new(permitted_params)
        render_custom_errors(validator, true) unless validator.valid?
      end
    end
  end
end
