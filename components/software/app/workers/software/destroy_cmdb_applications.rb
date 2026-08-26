class Software::DestroyCmdbApplications < BaseWorker
	sidekiq_options queue: :destroy_cmdb_config_items

  include Cmdb::ApplicationInstallationDestroyHelper

	def perform(args)
		@account = Account.current
    args = HashWithIndifferentAccess.new(args)
    set_current_user(args)
		begin
			# going unscoped because deleted is false in default scope
			apps = Cmdb::Application.unscoped.select(:id, :name, :status_id, :application_type, :created_at, :updated_at).where(deleted: 1, updated_at: args[:deleted_at], account_id: @account.id)
			@app_ids = apps.map(&:id)
      update_catalog_items
			Cmdb::ApplicationUser.select(:id).where("application_id in (?)", @app_ids).find_in_batches(batch_size: 300) do |app_users|
				@app_user_ids = app_users.map(&:id)
				clear_user_source_mappings
				clear_app_users
			end
			clear_app_installations
			clear_app_source_mappings
			clear_app_spends
      clear_app_requests
      clear_app_insights
      clear_relationships
      collect_data_to_central(apps)
			clear_apps
      after_destroy_callbacks
		rescue => e
			NewRelic::Agent.notice_error(e, { description: "Error while deleting cmdb applications in bulk", message: "#{e.backtrace.join("\n")}", account_id: @account.id} )
		end
	end

	private

  def update_catalog_items
    Catalog::Item.where('product_id IN (?)', @app_ids).update_all(product_id: nil)
  end

	def clear_app_installations
   conditions = ActiveRecord::Base.send(:sanitize_sql_array, ['application_id in (?)', @app_ids])
   bulk_delete_installations(conditions)
	end

  def clear_app_insights
    Cmdb::ApplicationInsight.select(:id).where('application_id in (?)', @app_ids)
      .find_in_batches(batch_size: 300) do |records|
        conditions = ActiveRecord::Base.send(:sanitize_sql_array, ["id in (?) ", records.map(&:id)])
        execute_sql(delete_query('cmdb_application_insights', @account.id, conditions))
      end
  end

  def clear_app_requests
    Cmdb::ApplicationRequest
      .select(:id)
      .where('item_id IN (?)', @app_ids)
      .find_in_batches(batch_size: 300) do |records|
        conditions = ActiveRecord::Base.send(:sanitize_sql_array, ["id IN (?) ", records.map(&:id)])
        execute_sql(delete_query('cmdb_requests', @account.id, conditions))
      end
  end

	def clear_user_source_mappings
		conditions = ActiveRecord::Base.send(:sanitize_sql_array, ["item_id in (?) AND item_type = #{Cmdb::SourceMapping::ITEM_TYPES[:application_user]}", @app_user_ids])
		execute_sql(delete_query('cmdb_source_mappings', @account.id, conditions))
	end

	def clear_app_source_mappings
		conditions = ActiveRecord::Base.send(:sanitize_sql_array, ["item_id in (?) AND item_type = #{Cmdb::SourceMapping::ITEM_TYPES[:application]}", @app_ids])
		execute_sql(delete_query('cmdb_source_mappings', @account.id, conditions))
	end

	def clear_app_users
		conditions = ActiveRecord::Base.send(:sanitize_sql_array, ["id in (?)", @app_user_ids])
		execute_sql(delete_query('cmdb_application_users', @account.id, conditions))
	end

	def clear_app_spends
		conditions = ActiveRecord::Base.send(:sanitize_sql_array, ["item_id in (?) AND item_type = #{Cmdb::Expense::ITEM_TYPES[:cmdb_application]}", @app_ids])
		execute_sql(delete_query('cmdb_expenses', @account.id, conditions))
	end

	def clear_apps
		conditions = ActiveRecord::Base.send(:sanitize_sql_array, ["id in (?)", @app_ids])
		execute_sql(delete_query('cmdb_applications', @account.id, conditions))
	end

	def delete_query(table_name, account_id, conditions = nil)
		"DELETE FROM #{table_name} WHERE account_id = #{account_id} #{'AND ' + conditions if conditions.present? }"
	end

	def execute_sql(delete_query)
		ActiveRecord::Base.execute(delete_query)
	end

	def clear_es_data
    begin
  		search_client = SearchService::Client.new(@account.id)
  		@app_ids.each do |app_id|
  			search_client.delete_object('softwareapplication', app_id)
  		end
    rescue => e
      Rails.logger.error("Error deleting cmdb applications in Search during app bulk delete: #{e.message}")
    end
	end

  def after_destroy_callbacks
    clear_es_data
    push_deleted_apps_to_central
    update_purchase_order_items
  end

  def push_deleted_apps_to_central
    begin
      destroy_payload = central_destroy_payload
      @app_ids.each do |app_id|
        central_push_object = FreshpipeServices::PushToCentral.new(nil)
        payload_params = destroy_payload.merge!(central_properties: @app_data[app_id])
        payload_params[:event_uuid] = @account.generate_event_id
        central_push_object.perform(payload_params.deep_symbolize_keys!)
      end
    rescue => e
      Rails.logger.error("Error in data push to central during cmdb applications bulk delete: #{e.message}")
    end
  end
  
  def update_purchase_order_items
    begin
      # Updating related purchase order items on software items deleted
      Pom::PurchaseOrderItem.update_all_in_batches({item_type_id: 3, item_id: nil},["item_id IN (?) AND item_type_id = 2", @app_ids])
    rescue => e
      Rails.logger.error("Error in updating related purchase order items on software items deleted: #{e.message}")
      NewRelic::Agent.notice_error(e, {description: 'Error in updating related purchase order items on software items deleted:'})
    end
  end

  def collect_data_to_central(apps)
    @app_data =
    apps.each_with_object({}) do |app, _hash|
      _hash[app.id] = app.blueprint.render_as_hash(app, view: :associated_skeleton)
    end
  end

  def central_destroy_payload
    @actor ||= Enrichment::Actor.new()
    action_epoch_time = Time.now.utc
    params = {
      class_name: 'Cmdb::Application',
      central_operation: 'destroy',
      accept: !!Account.current.enable_central_v2?,
      payload_type: 'cmdb_application_destroy',
      actor_payload: {
        id: @actor.id,
        name: @actor.name,
        type: @actor.type
      },
      action_epoch: action_epoch_time.to_f,
      event_timestamp: action_epoch_time,
      event_info: {
        ip_address: nil,
        message_uuid: nil
      },
      central_changes: {
        model_changes: {},
        system_changes: [],
        misc_changes: {}
      }
    }
    params
  end

  def clear_relationships
    Cmdb::CiRelationship.unscoped.where("account_id = ? AND deleted = true AND ((secondary_id in (?) AND secondary_type = 'Cmdb::Application') OR (primary_id in (?) AND primary_type = 'Cmdb::Application'))", @account.id, @app_ids, @app_ids).destroy_all
  end
end
