#--
# Copyright (c) 2010 Michael Berkovich, Geni Inc
#
# Permission is hereby granted, free of charge, to any person obtaining
# a copy of this software and associated documentation files (the
# "Software"), to deal in the Software without restriction, including
# without limitation the rights to use, copy, modify, merge, publish,
# distribute, sublicense, and/or sell copies of the Software, and to
# permit persons to whom the Software is furnished to do so, subject to
# the following conditions:
#
# The above copyright notice and this permission notice shall be
# included in all copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
# EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
# MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
# NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE
# LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION
# OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION
# WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
#++

class Wf::FilterController < ApplicationController
  # include AccessibleControllerMethods #can be taken when FD supports multiple groups in custom ticket filter
  
  skip_before_action :check_privilege

  before_action :chk_usr_permission, only: [:delete_filter, :update_filter]
  before_action :set_native_mobile, only: [:save_filter, :update_filter]
  
  def index
    view_filters = scoper.my_ticket_filters(current_user)
    index_process(view_filters)
  end

   def chk_usr_permission 
    @wf_filter = scoper.find_by(id: params[:id])
    return if @wf_filter.present? && user_accessible_filter?(@wf_filter)

    flash[:notice] = t(:'flash.general.access_denied')
    redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
   end

  def update_filter
    # https://freshworks.freshrelease.com/ws/FS/tasks/FS-110947 - Currently we are not filtering user access properly, created bug
    wf_filter = current_account.user_accesses.filter_accesses.find_by(accessible_id: params[:id])
    wf_filter = update_filter_process(wf_filter)
    respond_to do |format|
        format.any(:js, :html) {
          render partial: "save_filter",  :locals => { :redirect_path => helpdesk_filter_view_custom_path(wf_filter.key) }
        }
        format.nmobile{
          render json: { success: true }
        }
    end
  end
  
  def save_filter
    params.delete(:wf_id)
    params[:visibility][:user_id] = current_user.id
    unless privilege?(:manage_agents)
      params[:visibility][:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
      params[:visibility][:group_id] = nil
    end
    wf_filter = Helpdesk::Filters::CustomTicketFilter.deserialize_from_params(params)
    wf_filter =  save_filter_process(wf_filter)
    respond_to do |format|
      format.any(:js, :html) {
        render partial: "save_filter",  :locals => { :redirect_path => helpdesk_filter_view_custom_path(wf_filter.key) }
      }
      format.nmobile {
        render json: { filter: { id: wf_filter.key, name: wf_filter.name }, success: true }
      }
    end
  end

  def delete_filter
     if @wf_filter
       @wf_filter.destroy
       flash[:notice] = t("flash.filter.delete_success")
     end
     respond_to do |format|
      format.any(:html, :js) {
        redirect_to helpdesk_tickets_path
      }
      format.nmobile{
        render json: { success: true } 
      }
    end
  end
  
  protected
  
  def scoper
    current_account.ticket_filters
  end

  #  start - added following methods for Itil 
  def index_process(view_filters)
    @edit_filters = []
    view_filters.each do |filter|
      @edit_filters.push(filter) if user_accessible_filter?(filter)
    end
  end

  def user_accessible_filter?(filter)
    filter.accessible.user_id == current_user.id || privilege?(:manage_agents)
  end

  def save_filter_process(wf_filter)
    wf_filter.visibility = params[:visibility]#params[:custom_ticket_filter][:visibility]
    wf_filter.account_id = current_account.id
    wf_filter.workspace_id = params[:workspace_id]
    wf_filter.validate!
    err_str = ""
    if wf_filter.errors?
      wf_filter.errors.each do |name,value|
        err_str << "#{name}  #{value} <br />"  
      end
    else  
      wf_filter.save
      # if !params[:custom_ticket_filter][:visibility].blank?
      #   params[:custom_ticket_filter][:visibility][:visibility] ||= Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
      # end
      # create_helpdesk_accessible(wf_filter,"custom_ticket_filter")
    end
    wf_filter.key = wf_filter.id.to_s 
    
    unless err_str.empty?
      flash[:error] = err_str
    else
      flash[:notice] = t(:'flash.filter.save_success')
    end

    wf_filter
  end

  # end
  def update_filter_process(wf_filter)
    unless wf_filter.nil?
      wf_filter = wf_filter.accessible
      wf_filter.deserialize_from_params params
      wf_filter.visibility = params[:visibility] #params[:custom_ticket_filter][:visibility]
      wf_filter.save
      # update_helpdesk_accessible(wf_filter,"custom_ticket_filter") unless (params[:custom_ticket_filter][:visibility].blank? || params[:custom_ticket_filter][:visibility][:visibility].blank?)
      flash[:notice] = t(:'flash.filter.save_success')
    else
      flash[:error] = t('admin.getting_started.index.problem_updating') #possible dead code- if wf_filter is nil, code below will error out
    end
    wf_filter.key = wf_filter.id.to_s 
    wf_filter
  end

end
