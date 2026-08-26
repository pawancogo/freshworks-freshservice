# frozen_string_literal: true

class ServicebotController < ApiApplicationController
  skip_before_action :load_object
  # GET /api/_/servicebot/slack-groups
  def slack_groups
    if current_account.slack_app
      render_data(slack_groups_json)
    else
      render_base_error(:slack_not_integrated, :not_found)
    end
  end

  # GET /api/_/servicebot/gchat-spaces
  def gchat_spaces
    if current_account.gchat_app
      render_data(gchat_spaces_json)
    else
      render_base_error(:gchat_not_integrated, :not_found)
    end
  end
  # GET /api/_/servicebot/channel-users
  def channel_user
    if servicebot_user_realms.present?
      render_data(servicebot_user_realms_json)
    else
      render_base_error(:user_not_found, :not_found)
    end
  end

  def filter_users
    response = filter_users_service.call
    render_data(response.body, status: response.status)
  end

  # GET /api/_/servicebot/msteams-group-parents
  def msteams_group_parents
    render_data(msteams_group_parents_json)
  end

  # GET /api/_/servicebot/msteams-groups
  def msteams_groups
    render_data(msteams_groups_json)
  end

  # GET /api/_/servicebot/whitelisted-groups
  def whitelisted_groups
    render_data(whitelisted_groups_json)
  end

  private

  def slack_groups_json
    ServicebotBlueprint.render_as_hash(ServiceBot::Actions::SlackGroups.new(params: params).call, view: :slack_groups, root: :slack_groups)
  end

  def gchat_spaces_json
    ServicebotBlueprint.render_as_hash(ServiceBot::Actions::GchatGroups.new(params: params).call, view: :gchat_spaces, root: :gchat_spaces)
  end

  def servicebot_user_realms_json
    @_servicebot_user_realms_json ||= ServicebotBlueprint.render_as_hash(servicebot_user_realms, view: :channel_user)
  end

  def servicebot_user_realms
    @_servicebot_user_realms ||= servicebot_user.realms
  end

  def servicebot_user
    @_servicebot_user ||= ServiceBot::Actions::ChannelUser.new(params: { user_email: current_user.email })
  end

  def filter_users_service
    @_filter_users_service ||= ServiceBot::Collaboration::FilterUsers.new(params)
  end

  def msteams_group_parents_json
    ServicebotBlueprint.render_as_hash(msteams_group_parents_response, view: :msteams_group_parents, root: :msteams_group_parents)
  end

  def msteams_group_parents_response
    ServiceBot::Actions::GroupParents.new({ act_as: 'bot' }).fetch
  end

  def msteams_groups_json
    ServicebotBlueprint.render_as_hash(msteams_groups_response, view: :msteams_groups, root: :msteams_groups)
  end

  def msteams_groups_response
    ServiceBot::Actions::MsteamsGroups.new({ group_parent_id: params[:id], act_as: 'bot' }).fetch
  end

  def whitelisted_groups_json
    ServicebotBlueprint.render_as_hash(whitelisted_groups_response.select { |group| group[:is_bot_present] },
                                       view: :whitelisted_groups, root: :whitelisted_groups)
  end

  def whitelisted_groups_response
    ServiceBot::Actions::WhitelistedGroups.new(
      { channel_type: params[:channel_type] }
    ).call.body.with_indifferent_access.dig(:data, :items)
  end
end
