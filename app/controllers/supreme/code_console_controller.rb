class Supreme::CodeConsoleController < Fdadmin::DevopsMainController
  skip_before_action :check_freshops_subdomain, only: :execute_code
  before_action :freshops_sub_domain?, only: :execute_code
  def execute_code
    params[:code_operation_type] = 'read' if params[:code_operation_type].blank?
    if params[:code_operation_type] == 'write'
      GlobalSidekiqWorker.enqueue(SupremeConsoleWorker, params)
    else
      params[:set_queue] = :code_console_execution_read_only
      GlobalSidekiqWorker.enqueue(SupremeConsoleWorker, params)
    end

    respond_to do |format|
      format.json do
        render :json => {:status => "success"}
      end
    end
  end

  def get_shards
    shards = Sharding.all_shards - [ShardMapping.sandbox_shard]
    respond_to do |format|
      format.json do
        render json: shards
      end
    end
  end

  private

  def freshops_sub_domain?
    raise ActionController::RoutingError, 'Not Found' unless (FreshopsSubdomains | [ AppConfig[:non_live_supreme_endpoint][PodConfig['CURRENT_POD']] ]).include?(request&.subdomains&.first)
  end
end
