module Itil::CustomReports::Common::Helper
  def format_date_to_rfc(date_val)
    date_val ? date_val.to_datetime.rfc3339 : nil
  end

  def is_soft_deleted? (model_changes, action)
    flag = (action == FsRabbitMq::Constants::CRUD_TOKENS_BY_NAME[:destroy][0])
    if model_changes
      model_changes[:deleted] ? (flag || model_changes[:deleted][1]) : false
    else
      flag
    end
  end
end