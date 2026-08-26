# frozen_string_literal: true

module Ams
  module Ticket
    module TicketsTestHelper
      private

      def ticket_params_with_description_hash
        {
          requester_id: @account.system_user_from_cache.id,
          subject: Faker::Lorem.sentence,
          description: description_hash,
          status: rand(2..5),
          priority: TicketConstants::PRIORITY_NAMES_BY_KEY.keys.sample,
          tags: generate_tags,
          group_id: @group ? @group.id : Group.first.id,
          notes: Faker::Lorem.sentence,
          workspace_id:  Account.current.workspaces.primary_workspace&.display_id || ticket_workspace.display_id
        }
      end

      def description_hash
        {
          description: Faker::Lorem.paragraph,
          created_time: Time.now.iso8601,
          integration_name: Faker::Name.name,
          node: Faker::Name.name,
          metric_name: Faker::Name.name,
          metric_value: rand(10..100).to_s,
          resource: Faker::Name.name,
          tags: generate_tags
        }.stringify_keys
      end

      def generate_tags
        [Faker::Lorem.characters(number: 5), Faker::Lorem.characters(number: 5) + Faker::Lorem.characters(number: 5), Faker::Lorem.characters(number: 5) + Faker::Lorem.characters(number: 5) + Faker::Lorem.characters(number: 5)]
      end

      def major_incident_ticket_params
        ticket_params_with_description_hash.merge(ticket_type: Ams::Constants::TICKET_TYPE[:major_incident])
      end

      def ticket_workspace
        @account.workspaces.create({ name: Faker::Lorem.characters(number: 5), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:facilities], primary: 1 }).make_current
      end
    end
  end
end
