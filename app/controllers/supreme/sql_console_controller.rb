class Supreme::SqlConsoleController < Fdadmin::DevopsMainController

  STATUS = {
    :success => 1,
    :failure => 0
  }

  GLOBAL_TABLES = %w(domain_mappings shard_mappings sandbox_jobs organisations org_accounts software_directory cloned_instances discovery_configurations instance_services instance_service_module_mappings itam_migrations).freeze

  around_action :select_slave_shard , only: :execute_query, unless: :global_tables?

  def execute_query
    begin
      # We can add this to brakeman ignore list as the query comes from supreme and not able to use mysql2 escape because queries which contains '
      # will be prepending with \\ if we use mysql2 escape, which in turn becomes a invalid query.
      sql_res = ActiveRecord::Base.connection.execute(params[:query])
      query_hash = {
        :result => sql_res,
        :selected_columns => sql_res.fields,
        :status => STATUS[:success]
      }
    rescue Exception => exc
      NewRelic::Agent.notice_error(exc)
      logger.error("SQL Console Exception ::: #{exc.message}")
      query_hash = {
        :result => exc.message,
        :status => STATUS[:failure]
      }
    end
    respond_to do |format|
      format.json do
        render :json => query_hash
      end
    end
  end

  private

    def global_tables?
      table = /^select.*from `(\S+)` .*/i.match(params[:query])
      unless table.nil?
        return GLOBAL_TABLES.include?(table[1])
      end
      return false
    end

end