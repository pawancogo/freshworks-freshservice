class ContactMergeController < ApplicationController
  include ApplicationHelper
  include Itil::RequestersHelper

  before_action :source_user
  before_action :set_target_users, :check_limits, only: [:confirm, :merge]

  def new
    @contact_search = Array.new
    render :partial => "new"
  end

  def search
    begin
      items = search_users_from_service
    rescue
      items = scoper.preload(include_options).matching_users_from(params[:v]).not_in(@source_user).where({ string_uc04: nil })
    end
    r = { :results => search_results(items) }
    render :json => r.to_json
  end
  
  def confirm
    if Account.current.login_with_alias?
      @error_users = {}
      validate_target_users_alias
    end
    render :partial => "confirm"
  end
  
   def merge
    children_depts = []
    if @error.blank?
      target_users_emails = []
      @target_users.each do |target|
        target_users_emails << target.email
        children_depts << target.department_users.map(&:department_id)
        @source_user.department_head ||=  target.department_head #deleting target_user will reset privileges, hence capturing department_head here
        @source_user.change_department_head ||= target.change_department_head
        target.deleted = true
        target.user_emails.update_all({:user_id => @source_user.id, :primary_role => false, :verified => @source_user.active?})
        target.email = nil
        target.parent_id = @source_user.id
        target.skip_reverse_sync = true
        target.save
      end
      @source_user.department_users_attributes = {:department_id => children_depts.flatten.uniq.join(","), :build_only => true} 
      @source_user.save

      SidekiqWorker.enqueue(MergeRequesters, { account_id: current_account.id, parent: params[:parent_user], children: params[:target], child_user_emails: target_users_emails })
      # MergeContacts.perform_async({:parent => params[:parent_user], :children => params[:target]})
      flash[:notice] = msp_content_change('merge_contacts.merge_progress')
    else
      flash[:error] = t('merge_contacts.validation')+@error
    end
    redirect_to itil_requester_path(@source_user.id)
  end

  protected

    def scoper
      current_account.contacts
    end

  private
    def search_users_from_service
      page = 1
      per_page = 100
      account_id = current_account.id
      es_params = {
        search_term: params[:v],
        account_id: account_id,
        request_id: UUIDTools::UUID.timestamp_create.hexdigest,
        size: per_page,
        offset: per_page * (page.to_i - 1),
        sort_by: 'name', 
        sort_direction: 'asc',
        from: per_page * (page.to_i - 1),
        user_exclude_id: @source_user.id
      }

      Search::V2::QueryHandler.new({
        account_id:   account_id,
        context:      'merge_user_search',
        es_models:    { 'user' => { model: 'User', associations: [] } },
        current_page: page,
        offset:       per_page * (page.to_i - 1),
        types:        ['user'],
        es_params:    es_params,
        fallback:     true
      }).query_results
    end

    def search_results items
      items.map do |i| 
        {
          :id => i.id, 
          :name => h(i.name), 
          :email => i.email, 
          :title => i.job_title, 
          :user_emails => i.emails.join(","),
          :phone => i.phone.present?, 
          :searchKey => i.emails.join(",")+i.name, 
          :avatar => (i.avatar_url_with_expiry(:thumb, nil, 7.days.to_i) || "#{asset_host_url}/assets/fillers/profile_blank_thumb.gif")
        }
      end
    end

  def validate_target_users_alias
    response = check_user_is_in_org(@target_users, @source_user.email)
    unless response[:non_fs_user_emails].empty?
      @error_users[:non_fs_user_emails] = response[:non_fs_user_emails].join(', ')
      @error_users[:translation_path_non_fs_users] = (response[:non_fs_user_emails].length > User::SINGLE_USER_CNT) ? 'merge_contacts.user_exists_in_another_non_fs_account.plural' : 'merge_contacts.user_exists_in_another_non_fs_account.singular'
    end
    unless response[:agent_emails].empty?
      @error_users[:agent_emails] = response[:agent_emails].join(', ')
      @error_users[:translation_path_agents] = (response[:agent_emails].length > User::SINGLE_USER_CNT) ? 'merge_contacts.user_exists_in_another_fs_account.plural' : 'merge_contacts.user_exists_in_another_fs_account.singular'
    end
    unless response[:deactivated_users].empty?
      @error_users[:deactivated_users] = response[:deactivated_users].join(', ')
      @error_users[:translation_path_deactivated_users] = (response[:deactivated_users].length > User::SINGLE_USER_CNT) ? 'merge_contacts.user_exists_as_deactivated_state.plural' : 'merge_contacts.user_exists_as_deactivated_state.singular'
    end
    return unless response[:source_user_not_present]
    @error_users[:source_user_not_present] = @source_user.email
  end

    def source_user
      @source_user = scoper.find_by(id: params[:parent_user])
      unprocessable_entity if @source_user.nil?
    end

    def set_target_users
      @target_users = scoper.not_in(@source_user).where({id: params[:target]})
    end

    def check_limits
      @error=""
      User::MERGE_VALIDATIONS.each do |att|
        set_error(att[0], att[1]) if exceded_user_attribute(att[0], att[1])
      end
    end

    def exceded_user_attribute att, max #emails, 5
      [@source_user.send(att), @target_users.map{|x| x.send(att)}].flatten.compact.reject(&:empty?).length > max
    end

    def set_error att, max
      @error += "#{@error.blank? ? "" : ","} #{max} #{att}"
    end

    #overwritten in ITIL

    def include_options
      @@include_options ||= [:avatar]
    end
end