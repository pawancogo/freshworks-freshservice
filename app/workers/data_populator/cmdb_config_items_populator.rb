# frozen_string_literal: true
unless Rails.env.production?
  module DataPopulator
    class CmdbConfigItemsPopulator < BasePopulator
      sidekiq_options queue: :data_populator

      def perform(args)
        args.deep_symbolize_keys!
        additional_info = get_additional_info(args) || {}
        set_group_id(additional_info)
        set_agent_id(additional_info)
        additional_info[:workspace_id] = set_current_workspace(additional_info.delete(:workspace_id))
        set_ci_type_id(additional_info)
        args[:additional_info] = additional_info
        super(args)
      end

      private

      def set_group_id(additional_info)
        group_id = additional_info.delete(:group_id)
        if group_id.nil? || group_id == 'random'
          additional_info[:group_id] = Account.current.groups.sample.id
        else
          additional_info[:group_id] = group_id.split(',').sample
        end
      end

      def set_agent_id(additional_info)
        agent_id = additional_info.delete(:agent_id)
        if agent_id.nil? || agent_id == 'random'
          additional_info[:agent_id] = Account.current.agent_groups.where(group_id: additional_info[:group_id]).sample&.user_id
        else
          additional_info[:agent_id] = agent_id.split(',').sample
        end
      end

      def set_ci_type_id(additional_info)
        ci_type_id = additional_info.delete(:ci_type_id)
        if ci_type_id.nil? || ci_type_id == 'random'
          additional_info[:ci_type_id] = Account.current.ci_types.sample.id
        else
          additional_info[:ci_type_id] = ci_type_id.split(',').sample
        end
      end
    end
  end
end
