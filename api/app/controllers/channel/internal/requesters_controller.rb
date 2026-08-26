# frozen_string_literal: true

module Channel
  module Internal
    class RequestersController < ApiContactsController
      include Channel::Internal::InternalServicesConcern

      skip_before_action :before_load_object, :load_object, :after_load_object, only: [:fetch_requesters]
      skip_before_action :validate_filter_params, only: [:fetch_requesters]

      def fetch_requesters
        @items = fetch_by_ids
        render_options = { view: blueprint_view, root: :requesters }
        render_options[:meta] = ListMetaBuilder.new(@items) if private_api?
        render_blueprint(UserBlueprint, @items, render_options)
      end

      private

      def fetch_by_ids
        ids = params[:ids].split(',').map(&:strip).reject(&:blank?)
        if ids.blank?
          return private_api? ? scoper.none.paginate(page: page, per_page: per_page) : paginate_items(scoper.none)
        end
        filtered_contacts = scoper.where(id: ids).preload(:flexifield, :user_emails).order('users.name')
        private_api? ? filtered_contacts.paginate(page: page, per_page: per_page) : paginate_items(filtered_contacts)
      end

      def user_has_view_contacts_privilege?
        # Overrided method
        # This channel api is used in D42 so allowing to view contacts even if agent has view_ci privilege when user context is set.
        return true if request.headers['run-as-user'].blank?
        current_user.privilege?(:view_agents) || current_user.privilege?(:view_ci, nil, options: {check_for_any_workspace: true})
      end
    end
  end
end
