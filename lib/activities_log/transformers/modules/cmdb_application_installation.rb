# rubocop:disable ClassLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/MethodLength, Metrics/AbcSize, Style/FrozenStringLiteralComment

module ActivitiesLog::Transformers::Modules::CmdbApplicationInstallation
  def cmdb_application_installation(operation, activity)
    activity_content = activity[:content]
    version = activity_content[:application_version] if activity_content[:application_version]
    app_id = activity_content[:application_id]
    software_name = activity_content[:application_name]
    construct_application_content(app_id, software_name, version, operation)
  end

  def construct_application_content(app_id, software_name, version, operation)
    result = {}
    link_type = :application
    software_name = generate_link({type: link_type, name: software_name, id: app_id })
    if operation == 'create'
      result[:content] = version ? "added software - #{software_name} (#{bold_tag(version)})" : "added software - #{software_name}"
    elsif operation == 'update'
      result[:content] = version ? "updated software - #{software_name} (#{bold_tag(version)})" : "updated software - #{software_name}"
    else
      result[:content] = version ? "removed software - #{software_name} (#{bold_tag(version)})" : "removed software - #{software_name}"
    end
    result
  end
end
