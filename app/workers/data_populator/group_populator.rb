# frozen_string_literal: true
unless Rails.env.production?
  module DataPopulator
    class GroupPopulator < BasePopulator
      sidekiq_options queue: :data_populator

      def perform(args)
        args.deep_symbolize_keys!
        additional_info = get_additional_info(args) || {}
        additional_info[:manual_addition] = 1 if args[:func_name] == 'itil_requester_group'
        additional_info[:workspace_id] = set_current_workspace(additional_info.delete(:workspace_id)) if args[:func_name] == 'group'
        args[:additional_info] = additional_info
        super(args)
      end

      private

      def create_associations(func_name, association, additional_info)
        case association[:name]
        when 'itil_requester_group_mapping'
          create_requester_group_associations(func_name, association, additional_info);
        when 'agent_group'
          create_agent_group_associations(func_name, association, additional_info);
        else
          super
        end
      end

      def create_requester_group_associations(func_name, association, additional_info)
        additional_info.merge!({ requester_group: additional_info.delete(func_name) })
        association[:count].to_int.times do
          existing_group_requesters = additional_info.dig(:requester_group).reload.requesters.map(&:id)
          requesters = Account.current.requesters.where.not(id: existing_group_requesters)
          if requesters.blank?
            Rails.logger.warn('No requesters available to create requester group association')
            return
          end
          FactoryBot.create(:itil_requester_group_mapping, additional_info.merge({ requester_id: requesters.sample.id }))
        end
      end

      def create_agent_group_associations(func_name, association, additional_info)
        additional_info.merge!({ group: additional_info.delete(func_name) })
        association[:count].to_int.times do
          existing_group_agents = fetch_existing_group_agents(additional_info)
          agents = fetch_available_agents(existing_group_agents)
          if agents.blank?
            Rails.logger.warn('No agents available to create agent group association')
            return
          end
          create_agent_group(additional_info, agents)
        end
      end

      def fetch_existing_group_agents(additional_info)
        additional_info.dig(:group).reload.agents.map(&:id)
      end

      def fetch_available_agents(existing_group_agents)
        if Account.current.multi_workspace_mode?
          Workspace.current.users.technicians.where.not(id: existing_group_agents)
        else
          Account.current.users.technicians.where.not(id: existing_group_agents)
        end
      end

      def create_agent_group(additional_info, agents)
        FactoryBot.create(:agent_group, additional_info.merge({ user_id: agents.sample.id, workspace_id: Workspace.current.display_id }))
      end
    end
  end
end
