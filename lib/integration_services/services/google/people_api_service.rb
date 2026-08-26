# frozen_string_literal: true

module IntegrationServices::Services
  module Google
    class PeopleApiService
      MAX_CONNECTIONS_PER_PAGE = 1000

      def initialize(google_account, access_token)
        @google_account = google_account
        @access_token = access_token
        @people_api_client = ::Google::PeopleApi::Client.new(@google_account, @access_token)
      end

      def fetch_contact_group_person_objects(query_params)
        contact_group_ids = query_params[:group_ids]

        # Initial API request
        params = query_params.merge!(fetch_additional_query_params)
        people_connections = @people_api_client.fetch_user_connections(params)
        connections = people_connections['connections']
        # Reject contacts belonging to different contact groups
        people_connections['connections'] = filter_contacts(connections, contact_group_ids, query_params[:sync_type]) unless connections.length.zero?

        person_objects = []
        person_objects << people_connections['connections'] unless people_connections['connections'].length.zero?

        construct_people_connections_for_all_pages(query_params, people_connections, person_objects, contact_group_ids)
      end

      private

      def construct_people_connections_for_all_pages(query_params, people_connections, person_objects, contact_group_ids)
        page_limit = people_connections['totalItems'].present? ? people_connections['totalItems'] / MAX_CONNECTIONS_PER_PAGE : 0
        page_iterator = 0
        # Fetch all pages
        while page_iterator < page_limit
          params = query_params.merge!(fetch_additional_query_params(page_token: people_connections['nextPageToken']))
          people_connections = @people_api_client.fetch_user_connections(params)
          people_connections['connections'] = filter_contacts(people_connections['connections'], contact_group_ids, params[:sync_type])
          person_objects << people_connections['connections'] unless people_connections['connections'].length.zero?
          page_iterator += 1
        end
        save_sync_token(people_connections['nextSyncToken'])
        person_objects.flatten
      end

      def fetch_additional_query_params(options = {})
        hash = {
          page_size: MAX_CONNECTIONS_PER_PAGE,
          request_sync_token: true
        }
        hash[:page_token] = options[:page_token] if options[:page_token].present?
        hash[:sync_token] = options[:sync_token] if options[:sync_type].eql?(SyncType::SYNC_CONTACTS) && options[:sync_token].present?
        hash
      end

      def filter_contacts(connections, contact_group_ids, sync_type)
        # Filter contacts belonging to other contact groups
        filtered_connections = handle_mutated_contacts(connections, contact_group_ids)

        # Filter deleted contacts belonging to other contact groups
        filtered_connections = handle_deleted_contacts(filtered_connections) if sync_type == SyncType::SYNC_CONTACTS && filtered_connections.length.positive?
        filtered_connections
      end

      def handle_mutated_contacts(connections, contact_group_ids)
        connections.reject! do |connection|
          contact_memberships = connection['memberships']
          contact_memberships.present? && !contact_member_of_synced_group?(contact_memberships, contact_group_ids)
        end
        connections
      end

      def handle_deleted_contacts(connections)
        connections.reject! do |connection|
          user = @google_account.safe_send(:find_user_by_google_id, connection['resourceName'])
          connection.dig('metadata', 'deleted') && user.blank?
        end
        connections
      end

      def contact_member_of_synced_group?(memberships, contact_group_ids)
        memberships.select! { |membership| contact_group_ids.include? membership['contactGroupMembership']['contactGroupResourceName'] }
        memberships.length.positive?
      end

      def save_sync_token(sync_token)
        @google_account.sync_token = sync_token
        @google_account.save!
      end
    end
  end
end
