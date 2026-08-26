# frozen_string_literal: true

module InstanceManagement
  module Modules
    class CabConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Account.current.cabs.includes(%i[users])
      end

      def export(model)
        Itil::CabBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(cab_group, api_name, model_hash, import_options = {})
        cab_group ||= Account.current.cabs.new(api_name: api_name)
        transform_cab_members(cab_group, model_hash)
        cab_group.assign_attributes(model_hash)
        cab_group.save!
        import_result(:completed, cab_group)
      end

      private

      def transform_cab_members(group, model_hash)
        agent_group_mappings = model_hash.delete(:user_api_names)

        agent_group_hash = group.new_record? ? {} : group.agent_groups.map { |ag| [ag.user_id, ag.id] }.to_h
        agent_groups_attributes = []
        agent_group_mappings.each do |user_api_name|
          user_id = resolve(:UserConfiguration, user_api_name)
          next unless user_id
          agent_group = {}
          agent_group[:id] = agent_group_hash[user_id]
          agent_group[:user_id] = user_id
          agent_groups_attributes << agent_group
        end
        model_hash[:agent_groups_attributes] = agent_groups_attributes # perf check
      end

      def workspace_based_condition
        {}
      end

      def construct_hyperlink(model)
        "/itil/cabs/#{model.id}/edit"
      end

      def fallback_url(_workspace_id)
        '/itil/cabs'
      end
    end
  end
end
