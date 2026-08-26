# frozen_string_literal: true
module Itil
  module ModuleMappingsHelper
    module ChangeAssociations
      def build_changes_multi_association(item, change_ids, change_mapping_type = 'primary')
        change_ids.each do |change_id|
          mod_mapping = item.changes_mapping.build
          mod_mapping.write_attribute("#{change_mapping_type}_item_id", change_id)
          mod_mapping.save!
        end
      end

      def remove_changes_multi_association(item, change_ids, change_mapping_type = 'primary')
        mod_mapping = item.changes_mapping.where("#{change_mapping_type}_item_id" => change_ids)
        mod_mapping.destroy_all
      end
    end

    module ChangeCauseAssociations
      def build_change_causes_multi_association(item, change_ids, change_mapping_type = 'primary')
        change_ids.each do |change_id|
          mod_mapping = item.change_causes_mapping.build
          mod_mapping.write_attribute("#{change_mapping_type}_item_id", change_id)
          mod_mapping.save!
        end
      end

      def remove_change_causes_multi_association(item, change_ids, change_mapping_type = 'primary')
        mod_mapping = item.change_causes_mapping.where("#{change_mapping_type}_item_id" => change_ids)
        mod_mapping.destroy_all
      end
    end

    module TicketAssociations
      def build_tickets_multi_association(item, ticket_ids)
        ticket_ids.each do |ticket_id|
          mod_mapping = item.tickets_mapping.build
          mod_mapping.primary_item_id = ticket_id
          mod_mapping.save!
        end
      end

      def remove_tickets_multi_association(item, ticket_ids)
        mod_mapping = item.tickets_mapping.where(primary_item_id: ticket_ids)
        mod_mapping.destroy_all
      end
    end

    module TicketCauseAssociations
      def build_tickets_caused_multi_association(item, ticket_ids)
        ticket_ids.each do |ticket_id|
          mod_mapping = item.tickets_caused_mapping.build
          mod_mapping.primary_item_id = ticket_id
          mod_mapping.save!
        end
      end

      def remove_tickets_caused_multi_association(item, ticket_ids)
        mod_mapping = item.tickets_caused_mapping.where(primary_item_id: ticket_ids)
        mod_mapping.destroy_all
      end
    end

    module ProblemAssociations
      def build_problems_multi_association(item, problem_ids)
        problem_ids.each do |problem_id|
          problem_mapping = item.problems_mapping.build
          problem_mapping.secondary_item_id = problem_id
          problem_mapping.save!
        end
      end

      def remove_problems_multi_association(item, problem_ids)
        mod_mapping = item.problems_mapping.where(secondary_item_id: problem_ids)
        mod_mapping.destroy_all
      end
    end

    module JourneyRequestAssociations
      def build_journey_requests_multi_association(item, journey_request_ids)
        journey_request_ids.each do |journey_request_id|
          journey_request_mapping = item.journey_requests_mapping.build
          journey_request_mapping.secondary_item_id = journey_request_id
          journey_request_mapping.secondary_item_type = Itil::ModuleMapping::MODULES_CLASS_MAP[:journey_request]
          journey_request_mapping.save!
        end
      end

      def remove_journey_requests_multi_association(item, journey_request_ids)
        mod_mapping = item.journey_requests_mapping.where(secondary_item_id: journey_request_ids)
        mod_mapping.destroy_all
      end
    end
  end
end
