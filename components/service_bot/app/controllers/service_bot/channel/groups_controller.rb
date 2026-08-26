# frozen_string_literal: true

class ServiceBot::Channel::GroupsController < ServiceBot::ApplicationController
  include ServiceBotConcern
  include ServiceBot::PaginationConcern
  def index
    @response_data = channel_response(payload: groups_json)
    render '/response', status: :ok
  end

  def show
    @response_data = channel_response(payload: group_json)
    render '/response', status: :ok
  end

  # rubocop:disable Metrics/AbcSize, Rails/DynamicFindBy
  def channel_association
    @response_data = {}
    fs_group = scoper.find(params[nscname]['payload']['item']['context_id'])
    actor = params[nscname].dig('payload', 'actor', 'email')
    performed_by = current_account.users.find_by_user_emails(actor) if actor
    model_params = {}
    model_params[:channel_name] =  params[nscname]['payload']['item']['realm_channel_name']
    model_params[:associated] =  (params[nscname]['payload_type'] == 'conversation_create')
    model_params[:channel] =  params[nscname]['payload']['item']['realm']
    model_params[:performed_by] = performed_by
    fs_group.channel_association_callback(model_params)
    render '/response', status: :ok
  end
  # rubocop:enable Metrics/AbcSize, Rails/DynamicFindBy

  private

  def groups_json
    GroupBlueprint.render_as_hash(groups, view: :service_bot, root: :groups)
  end

  def group_json
    GroupBlueprint.render_as_hash(group, view: :service_bot, root: :group)
  end

  def scoper
    current_account.groups
  end

  def groups
    paginate_items(scoper.includes(:agents))
  end

  def group
    scoper.find(params[:id])
  end
end
