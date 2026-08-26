# frozen_string_literal: true
unless Rails.env.production?
  module DataPopulator
    class BasePopulator < BaseWorker
      sidekiq_options queue: :data_populator

      def perform(args)
        args.deep_symbolize_keys!
        begin
          push_populator_inprogress_count(args)
          disable_notification
          additional_info = get_additional_info(args)
          set_current_workspace(additional_info[:workspace_id])
          process_batches(args, additional_info)
          push_populator_complete_count(args)
        rescue => e
          handle_error(args, e)
        ensure
          enable_notification
        end
      end

      private

      def disable_notification
        EmailNotification.disable_notification(Account.current)
        Thread.current["zenimport_#{Account.current.id}"] = true
      end

      def enable_notification
        EmailNotification.enable!(Account.current)
        Thread.current["zenimport_#{Account.current.id}"] = false
      end

      def process_batches(args, additional_info)
        associations = additional_info&.delete(:associations)
        args[:batch_count].times do
          model = FactoryBot.create(args[:func_name].to_sym, additional_info)
          associations&.each do |association|
            create_associations(args[:func_name].to_sym, association, { args[:func_name] => model }.with_indifferent_access)
          end
        end
      end

      def handle_error(args, error)
        Rails.logger.error("Failed to populate data: for args: #{args} with error: #{error.full_message}")
        push_populator_failed_event(args, error: "#{error.message} #{error.backtrace.first(50).join("\n")}")
      end

      def get_requester_id(requester_id)
        return Account.current.all_contacts.except(:order).order(Arel.sql('RAND()')).first.id if requester_id.nil? || requester_id == 'random'
        requester_id.split(',').sample
      end

      def get_responder_id(responder_id)
        return Account.current.technicians.except(:order).order(Arel.sql('RAND()')).first.id if responder_id.nil? || responder_id == 'random'
        responder_id.split(',').sample
      end

      def get_department_id(department_id)
        return Account.current.departments.except(:order).order(Arel.sql('RAND()')).first.id if department_id.nil? || department_id == 'random'
        department_id.split(',').sample
      end

      def set_current_workspace(workspace_id)
        return Workspace.current.display_id if Workspace.current
        # randomly select and return the workspace except (Global => 1)
        workspaces = Account.current.workspaces_from_cache_by_display_ids
        workspace = (workspace_id.nil? || workspace_id == 'random') ? workspaces.except(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).values.sample : workspaces[workspace_id.to_s.split(',').sample.to_i]
        workspace.make_current
        workspace.display_id
      end

      def push_populator_complete_count(properties)
        DataPopulator::JobStatusSyncService.new(properties.merge({ status: 'completed' })).push_to_central
      end

      def push_populator_failed_event(properties, error: nil)
        DataPopulator::JobStatusSyncService.new(properties.merge({ status: 'failed', error: error })).push_to_central
      end

      def push_populator_inprogress_count(properties)
        return if BaseRedis.key_exists?(data_populator_inprogress_status_key(properties))
        DataPopulator::JobStatusSyncService.new(properties.merge({ status: 'inprogress' })).push_to_central
        BaseRedis.set_key_and_expiry(data_populator_inprogress_status_key(properties), true)
      end

      def data_populator_inprogress_status_key(properties)
        Redis::RedisKeys::DATA_POPULATOR_IN_PROGRESS_STATUS % { account_id: Account.current.id, populator_id: properties[:populator_id] }
      end

      def get_additional_info(params)
        if params[:additional_info].is_a?(String)
          additional_info = JSON.parse(params[:additional_info]) rescue {}
        else
          additional_info = params[:additional_info] unless params[:additional_info].nil?
        end
        additional_info&.with_indifferent_access
      end

      def create_associations(func_name, association, additional_info)
        FactoryBot.create_list(association[:name], association[:count], additional_info)
      end

      def set_non_business_current_workspace(args, workspace_ids)
        return Workspace.current.display_id if Workspace.current
        # randomly select and return the workspace only have template_type as (1 => IT)
        workspace = find_workspace(workspace_ids)
        validate_workspace(workspace, workspace_ids, args)
        workspace.make_current
        workspace.display_id
      end

      def find_workspace(workspace_ids)
        workspaces = Account.current.workspaces_from_cache.select { |ws| ws.template_type == Workspace::TEMPLATE_TYPE[:it] }
        if workspace_ids.present?
          workspaces.find { |ws| ws.display_id == workspace_ids.to_s.split(',').sample.to_i }
        else
          workspaces.sample
        end
      end

      def validate_workspace(workspace, workspace_ids, args)
        return unless workspace.nil?
        Rails.logger.error("Skipping data populator as business workspace id provided in request: #{workspace_ids} with args: #{args}")
        push_populator_failed_event(args, error: "Skipping data populator as Business workspace id provided in request workspace id #{workspace_ids}")
        raise StandardError.new("Business workspace id provided in request: #{workspace_ids}")
      end
    end
  end
end
