module Itil::CustomReports::Ticket::PropertiesHelper
  
  include TicketConstants

  def fetch_filter_choices filter_name,field=nil
    case filter_name
        when :ticket_type
            ticket_types = Account.current.ticket_types_from_cache.collect { |c| [c.id, c.value] }
            ticket_types.insert(0,[0,I18n.t('custom_reports.ticket.filter.all_tickets')])
            ticket_types
        when :priority
            PRIORITIES.map { |i| [i[2],I18n.t(i[1])] }
        when :source
            Helpdesk::TicketSource.source_choices_by_id
        when :status
            Account.current.ticket_status_values_from_cache.collect{|s| [s.status_id,CGI.unescapeHTML(s.name)]}
        when :group
            group_set = get_groups_from_cache
            if agent_scope.eql?(:group_tickets)
                scoped_group_ids = get_scoped_group_ids
                scoped_group_set = []
                group_set.each{|i| scoped_group_set << i if scoped_group_ids.include?(i[0]) }
                scoped_group_set
            elsif agent_scope == :all_tickets
                unaccessible_group = Account.current.secret_groups_enabled? ? User.current.unaccessible_group_ids_to_user : []
                scoped_group_set = []
                group_set.each { |i| scoped_group_set << i if unaccessible_group.exclude?(i[0]) }
                scoped_group_set
            else
                group_set
            end
        when :agent
            agent_set = get_agents_from_cache
            if agent_scope.eql?(:group_tickets)
                scoped_group_ids = get_scoped_group_ids
                scoped_agent_ids = ActiveRecord::Base.execute("select user_id from agent_groups where account_id = ? and group_id in (?) ", Account.current.id,scoped_group_ids).collect{|i| i}.flatten
                scoped_agent_set = [["-1", I18n.t('none')]]
                agent_set.each{|i| scoped_agent_set << i if scoped_agent_ids.include?(i[0]) }
                scoped_agent_set
            else
                agent_set
            end
        when :approval_status
            Itil::Approval::APPROVALS_STATUSES.map { |i| [i[2], Itil::Approval::translate_approval_name(i[1])] unless i[2].eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]) }.compact
        when :custom_dropdown
            field.picklist_values.collect{|i| [i.id,i.value]}   
        when :custom_checkbox
            Itil::CustomReports::Constants::ReportConstants::CHECKBOX_OPTIONS.collect{|i| [i[0],I18n.t("custom_reports.checkbox.#{i[1]}")]}
        when :fr_escalated,:is_escalated 
            Itil::CustomReports::Constants::TicketConstants.escalated_options
        when :first_response_status,:resolution_status
            Itil::CustomReports::Constants::TicketConstants.sla_violated_options
        when :survey_result
            Survey.survey_names
        when :impact
            IMPACTS.map{|i| [i[2],I18n.t(i[1])] }
        when :urgency
            URGENCIES.map{|i| [i[2],I18n.t(i[1])] }
        when :service_category
            Account.current.catalog_categories.collect { |c| [c.id, c.name]}
        when :service_item
            Account.current.catalog_items.collect { |i| [ i.id, i.name]}
        when :item_stage
            Catalog::RequestedItem::REQUESTED_ITEM_STAGE.collect {|i| [i[2], I18n.t(i[1])]}
    end
  end
end

def get_scoped_group_ids
    @scoped_group_ids ||= User.current.privileged_groups(:manage_tickets)
end