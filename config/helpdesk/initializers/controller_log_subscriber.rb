class ControllerLogSubscriber <  ActiveSupport::LogSubscriber
  
  # http://www.paperplanes.de/2012/3/14/on-notifications-logsubscribers-and-bringing-sanity-to-rails-logging.html

  def process_action(event)
    event.payload[:duration] = event.duration
    FsLogger.application(logging_format(event.payload))
  end

  def logging_format(payload)
    performance_metrics = TimeBandits.metrics

    payload[:db_runtime] = payload[:db_runtime].round(2) if payload[:db_runtime]
    payload[:view_runtime] = payload[:view_runtime].round(2) if payload[:view_runtime]
    payload[:duration] = payload[:duration].round(2)
    # Please inform devops when any change is made in the log_file_format
    # We need to make the corresponding change in sumologic(for indexing data) and in the recipe for UnityMedia (parsed application.log)
    "ip=#{payload[:ip]}, uid=#{payload[:uuid]}, a=#{payload[:account_id]}, usr=#{payload[:user_id]}, s=#{payload[:shard_name]}, d=#{payload[:domain]}, u=#{payload[:url]}, p=#{payload[:path]}, c=#{payload[:controller]}, acn=#{payload[:action]}, sip=#{payload[:server_ip]}, st=#{payload[:status]}, f=#{payload[:format]}, db=#{payload[:db_runtime]}, vw=#{payload[:view_runtime]}, rt=#{performance_metrics[:redis_time].round(2)}, rc=#{performance_metrics[:redis_calls]}, mc=#{performance_metrics[:memcache_calls]}, mdr=#{performance_metrics[:memcache_dup_reads]}, mt=#{performance_metrics[:memcache_time].round(2)}, drn=#{payload[:duration]}, #{"hdr=#{payload[:headers_bitmask_sum]}, " if payload[:headers_bitmask_sum]}tp=#{payload[:traceparent]}, #{"blk=#{payload[:api_v1_blk]}, " if payload[:api_v1_blk]}fwf=#{payload[:from_wf]}#{", mua=#{payload[:mua]}" if payload[:mua]}"
  end

end

ControllerLogSubscriber.attach_to :action_controller
