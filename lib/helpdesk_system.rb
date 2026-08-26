module HelpdeskSystem
  include AttachmentHelper

 def access_denied  
    store_location unless current_user
    respond_to do |format|
      format.html { 
        flash[:notice] = access_denied_message
        if pjax_request?
          render body: "abort"
        else
          redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
        end
      }
      format.js { 
        render :update do |page| 
          page.redirect_to :url => send(Helpdesk::ACCESS_DENIED_ROUTE)
        end
      }
      format.widget {
        render body:  (current_user ? I18n.t(:'flash.general.access_denied') :
                                        I18n.t(:'flash.general.need_login'))
      }
      format.any(:nmobile) do
        session.delete(:return_to)
        render json: current_user ? {access_denied: true} : {require_login: true}
      end
      format.any(:json) do
        session.delete(:return_to)
        current_user ? (render json: { access_denied: true }, status: :forbidden) : (render json: {require_login: true}, status: :unauthorized)
      end
    end
 end

  def daypass_not_available
    respond_to do |format|
      format.html do
        if pjax_request?
          render body: "abort"
        else
          redirect_to support_home_url
        end
      end
      format.js do
        render :update do |page|
          page.redirect_to url: support_home_url
        end
      end
      format.widget do
        render body: I18n.t('agent.insufficient_day_pass_for_portal')
      end
      format.any(:nmobile) do
        session.delete(:return_to)
        render json: {daypass_not_available: true}
      end
      format.any(:json) do
        session.delete(:return_to)
        render json: { daypass_not_available: true }, status: :forbidden
      end
    end
  end

 def password_expired?
  current_user_session && current_user_session.stale_record && current_user_session.stale_record.password_expired
 end

 def access_denied_message
   current_user ? I18n.t(:'flash.general.access_denied') : 
        password_expired? ? I18n.t(:'flash.general.password_expired') : I18n.t(:'flash.general.need_login')
 end

  def unprocessable_entity
    respond_to do |format|
      format.html {
        unless pjax_request?
          render :file => "#{Rails.root}/public/422.html", :status => :unprocessable_entity, :layout => false
        else
          render body: "abort", status: :unprocessable_entity
        end
      }
      format.json { 
        render :json => {:unprocessable_entity => true}}
      format.js { 
        render :update do |page| 
          page.redirect_to "/422.html"
        end
      }
      format.nmobile { render json: { unprocessable_entity: true } }
    end
  end

 protected
  
  #Method to check permission for normal attachments & cloud_files destroy.
  def check_destroy_permission
    can_destroy = false
    attachment_type = item_association
    @items.each do |base_item|
        item = base_item.send(attachment_type)
        case item
          when Helpdesk::Ticket, Helpdesk::Note, Catalog::RequestedItem
            if item.is_a?(Helpdesk::Note)
              note = item
              item = item.notable
            elsif item.is_a?(Catalog::RequestedItem)
              item = item.service_request
              item = item.major_ticket if item.minor_ticket? && current_user.try(:customer?)
            end
            if current_user && current_user.agent? && current_user.has_ticket_permission?(item)
              can_destroy = (note ? delete_note_attachment?(note) : delete_ticket_attachment(item))
            elsif current_user && current_user.customer? && note && note.private?
              can_destroy = false
            elsif current_user && note && note.user_id == current_user.id
              can_destroy = true
            elsif current_user && !note && item.requester_id == current_user.id
              can_destroy = true
            end
          when Itil::Note
            can_destroy = true if privilege?(item.notable.edit_privilege_key, nil, options: { workspace_id: item.notable.workspace_id })
          when Itil::Problem, Itil::Change, Itil::Release
            can_destroy = check_permission_pcr(item)
          when Itil::ProblemCause, Itil::ProblemSymptom, Itil::ProblemImpact
            can_destroy = true if privilege?(:edit_problems, nil, options: { workspace_id: item.problem.workspace_id })
          when Itil::BackoutPlan, Itil::ChangeImpact, Itil::ChangePlan, Itil::ChangeReason, Itil::ChangeReview, Itil::ChangeAnalysisPlan
            can_destroy = true if privilege?(:edit_changes, options: { workspace_id: item.change.workspace_id })
          when Itil::BuildPlan, Itil::TestPlan
            can_destroy = true if privilege?(:edit_releases, options: {workspace_id: item.release.workspace_id })
          when Cmdb::ConfigItem
            can_destroy = true if privilege?(:manage_ci, item, options: { workspace_id: item.workspace_id })
          when Solution::Article
            # In this case, item is a solution article
            can_destroy = privilege?(:publish_solution, nil, options: { workspace_id: item.workspace_id }) || privilege?(:publish_solution) && item.global_workspace?
          when Itil::FormTemplate
            can_destroy = true if template_priv? item
         when Pom::PurchaseOrder
            can_destroy = true if privilege?(:create_and_edit_purchase_orders, options: { workspace_id: item.workspace_id })
          when Survey
            can_destroy = true if privilege?(:admin_tasks) || privilege?(:manage_customer_satisfaction_surveys)
          # not sure if we allow helpdesk/cloud attachments for either of the below defined 3 cases
          when Account
            can_destroy = true if privilege?(:manage_account)
          when Post
            can_destroy = true if privilege?(:edit_topic) or (current_user && item.user_id == current_user.id)
          when User
            can_destroy = true if privilege?(:manage_agents) or (current_user && item.id == current_user.id)
          # check and remove else part - seems too generic
          when DocumentTemplate
            can_destroy = true if privilege?(:edit_service_catalog)
          when Itil::ItTask
            can_destroy = true if privilege?(:edit_journey_requests)
        when Cmdb::Contract
            workspace_id = item.workspace_id
            can_destroy = true if privilege?(:manage_contracts, item, options: { workspace_id: workspace_id })
          else
            can_destroy = true if privilege?("manage_#{item.class.name.demodulize.downcase.pluralize}".to_sym)
        end
        return can_destroy if Current.private_api?
        process_denied unless can_destroy
    end
  end

  def item_association
    if controller_name.to_sym.eql?(:attachments) || controller_name.to_sym.eql?(:itil_attachments)
      :attachable
    elsif controller_name.to_sym.eql?(:cloud_files)
      :droppable
    else
      process_denied
    end
  end

  def process_denied
    flash[:notice] = t(:'flash.general.access_denied')
    redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE) 
  end

  def check_permission_pcr(item)
    return false if current_user.blank?
    mod = item.class.name.downcase.demodulize
    privilege?("edit_#{mod}s".to_sym, item)
  end

  def template_priv? item
    mod_name = item.is_parent_template? ? Itil::FormTemplate::PARENT_TEMPLATES.invert[item.template_type] : :change
    privilege?(:"manage_#{mod_name}_templates", nil, options: { workspace_id: item.workspace_id })
  end
end
