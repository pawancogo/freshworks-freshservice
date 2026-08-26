class Fdadmin::FreshopsPodController < Fdadmin::DevopsMainController
  def clear_domain_mapping_cache_for_pods
   params[:domains].each {|domain| MemcacheKeys.delete_from_cache(domain)}
  end
  def set_shard_mapping_for_pods
    shard_mapping = ShardMapping.new(shard_mapping_params)
    shard_mapping.domains.build({:domain => params[:domain]})
    shard_mapping.save ? shard_mapping.id : nil
  end

  def remove_shard_mapping_for_pod
    shard_mapping = ShardMapping.find_by(account_id: params[:account_id])
    (shard_mapping && shard_mapping.destroy) ? true : false
  end

  def change_domain_mapping_for_pod
    domain_mapping = DomainMapping.find_by(account_id: params[:account_id], domain: params[:old_domain])
    (domain_mapping && domain_mapping.update_attribute(:domain,params[:new_domain])) ? domain_mapping.account_id : nil
  end
  def update_domain_mapping_for_pod
    if( !params[:custom_portal][:domain].blank? && ( params[:operation].eql?("create") || params[:old_domain].blank? ))
      account_id = params[:custom_portal].delete(:account_id)
      dm = DomainMapping.new(params[:custom_portal].permit(:portal_id, :account_id, :domain))
      dm.account_id = account_id
      dm.save
    else
      domain = params[:old_domain]
      domain_mapping = DomainMapping.find_by(domain: domain)
      if domain_mapping && domain_mapping.account_id.eql?(params[:custom_portal][:account_id].to_i)
        if params[:custom_portal][:domain].blank?
          domain_mapping.destroy ? true : false
        else
          return domain_mapping.update(params[:custom_portal].permit(:portal_id, :account_id, :domain)) ? true : false
        end
      else
        return false
      end
    end
  end

  def remove_domain_mapping_for_pod
    domain_mapping = DomainMapping.find_by(account_id: params[:account_id], domain: params[:domain])
    (domain_mapping && domain_mapping.destroy) ? true : false
  end

  def pod_endpoint
    status = safe_send(params[:target_method])
    render :json => {:account_id => status}
  end

  def fetch_pod_info
    if params && (params[:account_id] || params[:domain_name])
      selected_finder , parameter = select_finder_by_parameter
      domain_record = DomainMapping.find_by( selected_finder => parameter)
      shard_details = ShardMapping.find_by(account_id: domain_record.account_id) if domain_record
      result = shard_details ? set_return_params(shard_details.pod_info,domain_record.domain,"Account found",200) : set_return_params
    end
    return result if params[:target_method]
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def fetch_freshid_org_info
    result = {}
    if params && params[:account_id]
      Sharding.select_shard_of(params[:account_id]) do
        current_account = Account.fetch_by_id(params[:account_id]).make_current
        result[:org_details] = { org_domain: current_account.organisation_domain }
      end
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def generate_helpdesk_url
    DomainGenerator.generate_helpdesk_url(params[:company_name], params[:email_domain_name], params[:email_name], params[:random])
  end

  def update_version_info
    existing_version = BaseRedis.get_key(Itil::RedisKeys::SOFTWARE_VERSION)

    version_year, major_version, minor_version = existing_version&.split(".") #Array of 3 (year, major, minor)

    version_year = Date.today.year unless version_year

    if params[:is_year_first_deployment] && "true".eql?(params[:is_year_first_deployment])
      version_year = Date.today.year
      major_version = 0
      minor_version = 0
    end

    if params[:is_major] && "true".eql?(params[:is_major])
      minor_version = 0
      if params[:number_of_ga_epics] && params[:number_of_ga_epics].to_i > 1
        major_version = major_version.to_i + params[:number_of_ga_epics].to_i
      else
        major_version = major_version.to_i + 1
      end
    else
      minor_version = minor_version.to_i + 1
    end
    major_version = major_version.to_s.rjust(2, "0")
    minor_version = minor_version.to_s.rjust(2, "0")
    new_version = [version_year, major_version, minor_version].join(".")
    BaseRedis.set_key(Itil::RedisKeys::SOFTWARE_VERSION, new_version)
    render json: {message: "Succesfully updated to #{new_version}"}
  end

  def trigger_cross_pod_clone_worker
    begin
      if cross_pod_im_flow_enabled?
        args = params.permit!.to_h
        args.delete(:org_domain)
        GlobalSidekiqWorker.enqueue(Account::TriggerCrossPodClone, args)
      else
        args = {
          signup_params: params[:signup_params],
          options: params[:options],
          s3_path: params[:s3_path],
          notify_to: params[:notify_to],
          source_domain: params[:source_domain],
          parent_account_support_v2_enabled: params[:parent_account_support_v2_enabled],
          parent_freshid_v2_enabled: params[:parent_freshid_v2_enabled],
          source_region: params[:source_region]
        }
        GlobalSidekiqWorker.enqueue(Account::TriggerClone, args)
      end
      true
    rescue => e
      Rails.logger.info "Error while triggering clone, #{e.inspect}"
      return false
    end
  end

  def set_return_params(pod_info=nil,domain=nil,message="Account not found",status=404)
    return {
      pod_info: pod_info,
      domain: domain,
      message: message,
      status: status
    }
  end

  def select_finder_by_parameter
    return "account_id" , params[:account_id] if params[:account_id]
    return "domain" , params[:domain_name] if params[:domain_name]
  end


  private

  def shard_mapping_params
    params[:shard].permit(:account_id, :shard_name, :status, :pod_info, :region)
  end

  def cross_pod_im_flow_enabled?
    redis_value = BaseRedis.get_key(Redis::RedisKeys::DETACHED_CLONE_CROSS_POD_IM_FLOW)
    cross_pod_im_flow = false
    if redis_value == 'true'
      cross_pod_im_flow = true
    elsif redis_value.present?
      begin
        parsed_value = JSON.parse(redis_value)
        cross_pod_im_flow = true if parsed_value.is_a?(Array) && parsed_value.include?(params[:source_account_id])
      rescue JSON::ParserError => e
        Rails.logger.info "Error while parsing JSON, #{e.inspect}"
      end
    end
    cross_pod_im_flow
  end
end