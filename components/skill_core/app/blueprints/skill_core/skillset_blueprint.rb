# frozen_string_literal: true

module SkillCore
  class SkillsetBlueprint < ApplicationBlueprint
    view :common do
      fields :id, :description, :workspace_id, :default, :parent_id,
             :position, :created_at, :updated_at
      field :name do |skillset|
        skillset.display_name
      end
      field :lock_version, name: :version
      field :state_before_type_cast, name: :state
      field :status_before_type_cast, name: :status
      field :keywords do |skillset|
        Array(skillset.meta[:keywords])
      end
      field :sample_ticket_ids do |skillset|
        Array(skillset.meta[:sample_ticket_ids])
      end
    end

    view :private_api_index do
      include_view :common
      field :state_changes, if: ->(_skillset, options) { options[:include_options]&.include?(:state_changes) } do |skillset|
        ::SkillCore::Skillsets::StateChangeComputer.compute(skillset)
      end
    end

    view :draft_changes do
      fields :id, :name, :parent_id, :state
      field :state_changes do |skillset|
        ::SkillCore::Skillsets::StateChangeComputer.compute(skillset)
      end
    end

    view :private_api_show do
      include_view :common
      association :sample_tickets, blueprint: ::Ticket::TicketBlueprint, view: :skillset_data_view do |skillset|
        ::SkillCore::EntityFetchService.fetch_tickets(display_ids: skillset.meta[:sample_ticket_ids])
      end
    end

    view :presets do
      fields :id, :name, :description, :keywords
    end
  end
end
