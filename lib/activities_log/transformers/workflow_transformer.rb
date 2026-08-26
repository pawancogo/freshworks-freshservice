# rubocop:disable ClassLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/MethodLength, Metrics/AbcSize, Style/FrozenStringLiteralComment
class ActivitiesLog::Transformers::WorkflowTransformer < ActivitiesLog::Transformers::ActivityTransformer
  include DateTimeFormatter
  include Va::WfAutomationDefinition
  include ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer
  include ActivitiesLog::Transformers::Modules::ConditionNodesTransformer
  include ActivitiesLog::Transformers::Modules::EventNodesTransformer
  include ActivitiesLog::Transformers::Modules::ActionNodesTransformer
  include ActivitiesLog::Transformers::Modules::SubflowNodesTransformer
  include ActivitiesLog::Transformers::Modules::LoopBlockNodesTransformer
  include ActivitiesLog::Transformers::Modules::SubflowDefsTransformer
  include ActivitiesLog::Transformers::Modules::ParserNodeTransformer
  include ActivitiesLog::Transformers::Modules::WebrequestNodeTransformer
  include ActivitiesLog::Transformers::Modules::TimerNodeTransformer
  include ActivitiesLog::Transformers::Modules::ExpressionNodeTransformer
  include ActivitiesLog::Transformers::Modules::OrchestrationNodeTransformer
  include ActivitiesLog::Transformers::Modules::ReaderNodeTransformer

  def transform
    unless @response['data'].blank?
      @start_token = @response['links'].blank? ? '' : extract_start_token(@response['links'][0]['href'])
      @response = @response['data']
    end
    parsed_activities = []
    @response.each do |activity|
      newrelic_begin_rescue do
        activity = activity.with_indifferent_access
        if activity[:actor][:type] == USER_TYPE && activity[:actor][:name] != 'System'
          parsed_activity = {
              actor: {
                  id: activity[:actor][:id].to_i,
                  name: activity[:content][:actor_name]
              }
          }
        else
          # author_type = Cmdb::ConfigItem.find_by(display_id: activity[:object][:id]).author_type - to be used after workflow change - central push
          parsed_activity = {
              actor: {
                  id: activity[:actor][:id].to_i,
                  name: activity[:content][:actor_name]
              },
              system_executed: true
          }
        end
        result = send(activity[:action], activity)
        next if result[:content].blank?
        parsed_activity[:content] = result[:content] if result[:content]
        parsed_activity[:sub_contents] = result[:sub_contents] if result[:sub_contents]
        current_user = User.current
        parsed_activity[:timestamp] = Time.at(activity[:timestamp] / (1000)).utc
        parsed_activity[:created_at] = formated_date(Time.at(activity[:timestamp] / (1000)).in_time_zone(current_user.time_zone), { include_year: 'true'})
        parsed_activity[:is_parser] = result[:parser] if result[:parser]
        parsed_activities.push(parsed_activity)
      end
    end
    if parsed_activities.present? && @response.present?
      parsed_activities.last[:before_time] = @params_obj[:before]
      parsed_activities.last[:start_token] = @start_token
    end
    parsed_activities
  end
end
